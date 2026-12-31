import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/data/backup/backups.dart';
import 'package:plantcare/data/backup/sealed_file.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/device_memory.dart';
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/data/plant_store.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/domain/milestone.dart';

const password = 'monsoon garden';
const quick = PasswordCost(memoryKib: 64, passes: 1);
final today = CalendarDay(2027, 1, 20);

/// One phone with its own data.
class Phone {
  Phone(this.folder)
    : db = AppDatabase(NativeDatabase.memory()),
      photos = PhotoFiles(Directory('${folder.path}/home/photos')) {
    Directory('${folder.path}/home').createSync(recursive: true);
    backups = Backups(
      db,
      photos,
      work: Directory('${folder.path}/work'),
      home: Directory('${folder.path}/home'),
      cost: quick,
    );
  }

  final Directory folder;
  final AppDatabase db;
  final PhotoFiles photos;
  late final store = PlantStore(db);
  late final Backups backups;

  Future<String> add(String name, {int photoSize = 0, String? spaceId}) async {
    final id = PlantStore.newId();
    await store.savePlant(
      id: id,
      name: name,
      today: today,
      spaceId: spaceId,
      growsIn: GrowsIn.hanging,
      notes: 'From "Amma",\nsouth side',
      lastWatered: today + -3,
      rules: {
        CareKind.water: CheckRule(Dryness.surface, startDays: 4.5),
        CareKind.feed: IntervalRule(34, 42, 50),
      },
    );
    if (photoSize > 0) {
      final photo = PlantPhoto(
        id: PlantStore.newId(),
        takenOn: today,
        file: '${PlantStore.newId()}.jpg',
        thumbnail: '${PlantStore.newId()}_small.jpg',
      );
      final random = Random(photoSize);
      photos.folder.createSync(recursive: true);
      for (final (name, size) in [
        (photo.file, photoSize),
        (photo.thumbnail, 9),
      ]) {
        File(photos.pathOf(name)).writeAsBytesSync(
          Uint8List.fromList([
            for (var i = 0; i < size; i++) random.nextInt(256),
          ]),
        );
      }
      await store.addPhoto(id, photo);
    }
    return id;
  }
}

String told(Garden garden) => jsonEncode([
  for (final space in garden.spaces) [space.id, space.name, space.kind.name],
  for (final plant in garden.plants)
    [
      plant.id,
      plant.name,
      plant.spaceId,
      plant.notes,
      plant.growsIn.name,
      plant.status.name,
      '${plant.currentRule(CareKind.water)?.after(today)}',
      '${plant.currentRule(CareKind.feed)?.after(today)}',
      for (final e in plant.history)
        '${e.id} ${e.care.name} ${e.event.day} ${e.event.action.name} '
            '${e.event.soil?.name} ${e.event.until}',
      for (final p in plant.photos) '${p.id} ${p.takenOn} ${p.file}',
    ],
]);

void main() {
  late Directory folder;
  late Phone old;
  late Phone fresh;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('plantcare');
    old = Phone(Directory('${folder.path}/old'));
    fresh = Phone(Directory('${folder.path}/fresh'));
  });
  tearDown(() async {
    await old.db.close();
    await fresh.db.close();
    folder.deleteSync(recursive: true);
  });

  Future<File> filled({Milestone? milestone}) async {
    final space = await old.store.addSpace('Balcony', SpaceKind.outdoor);
    // Smaller than a piece, exactly one, and several.
    final id = await old.add('Tulsi', photoSize: 1000, spaceId: space);
    if (milestone != null) await old.store.addMilestone(id, milestone);
    await old.add('மல்லி 🌼', photoSize: SealedFormat.piece);
    await old.add('Rose', photoSize: 2 * SealedFormat.piece + 77);
    await old.store.record([
      // The order within a day matters.
      (plantId: id, care: CareKind.water, event: CareEvent.stillMoist(today)),
      (
        plantId: id,
        care: CareKind.water,
        event: CareEvent.done(today, soil: Soil.veryDry),
      ),
      (
        plantId: id,
        care: CareKind.water,
        event: CareEvent.postponed(today, today + 2),
      ),
    ]);
    await old.store.savePreferences(
      const PlanPreferences(blockedWeekdays: {2}),
    );
    return old.backups.make(password, today: today);
  }

  test('a new phone gets everything back', () async {
    final milestone = Milestone(today, MilestoneKind.harvest);
    final file = await filled(milestone: milestone);
    expect(file.path, endsWith('plantcare-2027-01-20.plantcare'));
    final opened = await fresh.backups.open(file.path, password);
    expect((opened.plants, opened.photos, opened.entries), (3, 3, 6));
    expect((await fresh.store.readGarden()).plants, isEmpty);
    await fresh.backups.restore(opened);

    final garden = await fresh.store.readGarden();
    expect(
      garden.plants.singleWhere((p) => p.name == 'Tulsi').notes,
      endsWith(milestone.line),
    );
    expect(told(garden), told(await old.store.readGarden()));
    expect((await fresh.store.readPreferences()).blockedWeekdays, {2});
    for (final plant in garden.plants) {
      final photo = plant.photos.single;
      for (final name in [photo.file, photo.thumbnail]) {
        expect(
          File(fresh.photos.pathOf(name)).readAsBytesSync(),
          File(old.photos.pathOf(name)).readAsBytesSync(),
        );
      }
    }
    // The plan is the same as well.
    String plan(Garden garden) => garden
        .plan(today, const PlanPreferences())
        .rounds
        .map((r) => r.care)
        .join();
    expect(plan(garden), plan(await old.store.readGarden()));
  });

  test('nothing private can be read in the file', () async {
    final file = await filled();
    final text = latin1.decode(file.readAsBytesSync());
    for (final word in ['Tulsi', 'Balcony', '_small.jpg', 'care_events']) {
      expect(text, isNot(contains(word)));
    }
  });

  test('a wrong password changes nothing', () async {
    final file = await filled();
    await fresh.add('Mine');
    final before = told(await fresh.store.readGarden());
    await expectLater(
      fresh.backups.open(file.path, 'monsoon gardem'),
      throwsA(isA<CannotOpenException>()),
    );
    expect(told(await fresh.store.readGarden()), before);
    expect(
      Directory('${fresh.folder.path}/work/restore').existsSync(),
      isFalse,
    );
  });

  test('a short password is refused', () {
    expect(old.backups.make('1234567', today: today), throwsArgumentError);
  });

  test('a damaged, cut, longer or rearranged file is refused', () async {
    final file = await filled();
    final whole = file.readAsBytesSync();
    final start = 13 + ByteData.sublistView(whole, 9).getUint32(0);
    const piece = SealedFormat.piece + SealedFormat.macLength;
    Uint8List change(int at) => Uint8List.fromList(whole)..[at] ^= 1;
    final wrong = {
      'empty': Uint8List(0),
      'other file': Uint8List.fromList(utf8.encode('hello ' * 100)),
      'name changed': change(3),
      'header changed': change(40),
      'first piece changed': change(start + 5),
      'last piece changed': change(whole.length - 20),
      'last byte changed': change(whole.length - 1),
      'last byte missing': whole.sublist(0, whole.length - 1),
      'cut after a whole piece': whole.sublist(0, start + piece),
      'cut after two': whole.sublist(0, start + 2 * piece),
      'byte added': Uint8List.fromList([...whole, 0]),
      'piece left out': Uint8List.fromList([
        ...whole.sublist(0, start + piece),
        ...whole.sublist(start + 2 * piece),
      ]),
      'pieces swapped': Uint8List.fromList([
        ...whole.sublist(0, start),
        ...whole.sublist(start + piece, start + 2 * piece),
        ...whole.sublist(start, start + piece),
        ...whole.sublist(start + 2 * piece),
      ]),
    };
    await fresh.add('Mine');
    final before = told(await fresh.store.readGarden());
    for (final MapEntry(key: what, value: bytes) in wrong.entries) {
      final bad = File('${folder.path}/bad')..writeAsBytesSync(bytes);
      await expectLater(
        fresh.backups.open(bad.path, password),
        throwsA(anyOf(isA<CannotOpenException>(), isA<NotABackupException>())),
        reason: what,
      );
    }
    expect(told(await fresh.store.readGarden()), before);
  });

  test('a file that asks for too much memory is refused', () async {
    final header = utf8.encode(
      jsonEncode({
        'kdf': 'argon2id',
        'memory': 1 << 30,
        'passes': 1,
        'salt': base64Encode(List.filled(16, 1)),
        'nonce': base64Encode(List.filled(16, 1)),
      }),
    );
    final bad = File('${folder.path}/bad')
      ..writeAsBytesSync([
        ...latin1.encode('PLNTCARE'),
        1,
        ...(ByteData(4)..setUint32(0, header.length)).buffer.asUint8List(),
        ...header,
        ...List.filled(100, 0),
      ]);
    await expectLater(
      fresh.backups.open(bad.path, password),
      throwsA(isA<NotABackupException>()),
    );
  });

  /// A well-sealed file with anything inside, as only somebody who knows the
  /// password could make it.
  Future<File> sealed(
    Object? data, {
    List<(String, List<int>)> files = const [],
  }) async {
    final file = File('${folder.path}/made.plantcare');
    final out = file.openSync(mode: FileMode.write);
    final writer = await SealedWriter.create(out, password, cost: quick);
    for (final (name, bytes) in [
      ('data.json', utf8.encode(jsonEncode(data))),
      ...files,
    ]) {
      await writer.add(
        (ByteData(2)..setUint16(0, name.length)).buffer.asUint8List(),
      );
      await writer.add(latin1.encode(name));
      await writer.add(
        (ByteData(8)..setUint64(0, bytes.length)).buffer.asUint8List(),
      );
      await writer.add(bytes);
    }
    await writer.add([0, 0]);
    await writer.close();
    out.closeSync();
    return file;
  }

  Map<String, Object?> data({int schema = 1, Map<String, Object?>? tables}) => {
    'app': 'plantcare',
    'schema': schema,
    'madeAt': 1,
    'tables': {
      for (final name in [
        'spaces',
        'plants',
        'care_rules',
        'care_events',
        'photos',
        'settings',
      ])
        name: <Object?>[],
      ...?tables,
    },
  };

  test('odd content is refused, and cannot write outside', () async {
    Future<void> refused(
      Object? data, [
      List<(String, List<int>)> files = const [],
    ]) async => expectLater(
      fresh.backups.open((await sealed(data, files: files)).path, password),
      throwsA(isA<NotABackupException>()),
    );
    // This one is right, so the others fail for their own reason.
    await fresh.backups.open((await sealed(data())).path, password);
    await refused(null);
    await refused({'app': 'other'});
    await refused(data(tables: {'plants': 5}));
    await refused(
      data(
        tables: {
          'plants': [
            {'id; DROP TABLE plants': 1},
          ],
        },
      ),
    );
    await refused(
      data(
        tables: {
          'plants': [
            {'id': 'a'},
          ],
        },
      ),
    );
    await refused(
      data(
        tables: {
          'care_events': [
            {
              'id': 'e',
              'created_at': 1,
              'updated_at': 1,
              'plant_id': 'nobody',
              'care': 'water',
              'action': 'done',
              'happened_on': '2027-01-01',
            },
          ],
        },
      ),
    );
    for (final name in ['../evil.jpg', '/evil.jpg', 'x.jpg', 'plants.sqlite']) {
      await refused(data(), [
        (name, [1]),
      ]);
    }
    expect(
      folder.listSync(recursive: true).where((f) => f.path.contains('evil')),
      isEmpty,
    );
    await expectLater(
      fresh.backups.open((await sealed(data(schema: 99))).path, password),
      throwsA(isA<NewerBackupException>()),
    );
  });

  test('what was here before a restore can be brought back', () async {
    final file = await filled();
    await fresh.add('Mine', photoSize: 500);
    final mine = told(await fresh.store.readGarden());
    final photo = (await fresh.store.readGarden()).plants.single.cover!.file;
    expect(await fresh.backups.replacedAt(), isNull);
    await fresh.backups.restore(await fresh.backups.open(file.path, password));
    final restored = told(await fresh.store.readGarden());
    expect(restored, isNot(mine));

    // Its photo survives tidying up in between.
    final later = DateTime.now().add(const Duration(days: 29));
    Future<void> tidy(DateTime now) async => fresh.photos.tidy({
      ...await fresh.store.tidy(now: now),
      ...await fresh.backups.neededPhotos(now: now),
    }, now: now.add(const Duration(days: 30)));
    await tidy(later);
    expect(File(fresh.photos.pathOf(photo)).existsSync(), isTrue);

    await fresh.backups.bringBack();
    expect(told(await fresh.store.readGarden()), mine);
    // And there again.
    await fresh.backups.bringBack();
    expect(told(await fresh.store.readGarden()), restored);

    await tidy(later.add(const Duration(days: 5)));
    expect(await fresh.backups.replacedAt(), isNull);
    expect(File(fresh.photos.pathOf(photo)).existsSync(), isFalse);
  });

  test('what only this phone knows stays here', () async {
    await DeviceMemory(old.db).write('backup', 'old');
    final file = await filled();
    final memory = DeviceMemory(fresh.db);
    await memory.write('backup', 'mine');
    await fresh.backups.restore(await fresh.backups.open(file.path, password));
    expect(await memory.read('backup'), 'mine');
  });

  test('removed things and missing photos do not get in the way', () async {
    final gone = await old.add('Gone', photoSize: 300);
    await old.add('Here', photoSize: 300);
    await old.store.removePlant(gone);
    final photo = (await old.store.readGarden()).plants.single.photos.single;
    File(old.photos.pathOf(photo.file)).deleteSync();
    final file = await old.backups.make(password, today: today);
    final opened = await fresh.backups.open(file.path, password);
    expect((opened.plants, opened.photos), (1, 1));
    await fresh.backups.restore(opened);
    expect((await fresh.store.readGarden()).plants.single.name, 'Here');
  });

  test('the export can be read by anybody', () async {
    await filled();
    final id = await old.add('=cmd()', photoSize: 100);
    await old.store.setStatus(id, PlantStatus.givenAway);
    final file = await old.backups.export(today: today);
    final zip = ZipDecoder().decodeBytes(file.readAsBytesSync());
    String text(String name) => utf8.decode(zip.findFile(name)!.content);
    expect(text('plants.csv'), contains('"From ""Amma"",\nsouth side"'));
    expect(text('plants.csv'), contains("'=cmd()"));
    expect(text('plants.csv'), contains('மல்லி'));
    expect(text('spaces.csv'), contains('Balcony,outdoor'));
    expect(
      text('history.csv'),
      contains('2027-01-20,Tulsi,water,done,veryDry,'),
    );
    final photos = zip.files.where((f) => f.name.startsWith('photos/'));
    expect(photos, hasLength(4));
    final tulsi = photos.firstWhere((f) => f.name.contains('Tulsi'));
    final original = (await old.store.readGarden()).plants
        .firstWhere((plant) => plant.name == 'Tulsi')
        .cover!;
    expect(
      tulsi.content,
      File(old.photos.pathOf(original.file)).readAsBytesSync(),
    );
  });

  test('erasing leaves nothing', () async {
    final file = await filled();
    await old.backups.restore(await old.backups.open(file.path, password));
    await old.backups.eraseEverything();
    expect((await old.store.readGarden()).plants, isEmpty);
    expect((await old.store.readPreferences()).blockedWeekdays, isEmpty);
    expect(old.folder.listSync(recursive: true).whereType<File>(), isEmpty);
  });
}
