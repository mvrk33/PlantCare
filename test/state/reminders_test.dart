import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/device_memory.dart';
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/state/outlook.dart';
import 'package:plantcare/state/providers.dart';
import 'package:plantcare/state/reminders.dart';

import 'fake_scheduler.dart';

void main() {
  final monday = CalendarDay(2027, 1, 4);
  late AppDatabase db;
  late PlantStore store;
  late FakeScheduler phone;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = PlantStore(db);
    phone = FakeScheduler();
    now = DateTime(2027, 1, 4, 7);
  });
  tearDown(() => db.close());

  Future<ProviderContainer> start() async {
    final app = ProviderContainer.test(
      overrides: [
        storeProvider.overrideWithValue(store),
        deviceMemoryProvider.overrideWithValue(DeviceMemory(db)),
        photoFilesProvider.overrideWithValue(PhotoFiles(Directory('photos'))),
        clockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(phone),
        runApartProvider.overrideWithValue(<T>(work) async => work()),
      ],
    );
    app.listen(reminderKeeperProvider, (_, _) {});
    await pumpEventQueue(times: 100);
    return app;
  }

  Future<String> add(String name, {int ago = 0, String? spaceId}) async {
    final id = PlantStore.newId();
    await store.savePlant(
      id: id,
      name: name,
      today: monday + -30,
      spaceId: spaceId,
      lastWatered: monday + -ago,
      rules: {CareKind.water: IntervalRule(3, 3, 3)},
    );
    return id;
  }

  List<String> told() => [
    for (final note in phone.notes!)
      '${note.day.since(monday)} ${note.title} | ${note.text}',
  ];

  test('nothing is planned, and no permission asked, before a yes', () async {
    await add('Fern', ago: 3);
    await start();
    expect(phone.notes, isNull);
    expect(phone.calls, ['clear']);
  });

  test('says which plants wait, and never falls silent', () async {
    final balcony = await store.addSpace('Balcony', SpaceKind.outdoor);
    await add('Tulsi', ago: 3, spaceId: balcony);
    await add('Aloe', ago: 1);
    final app = await start();
    final settings = app.read(reminderSettingsProvider.notifier);
    await settings.setPlain(isPlain: true);
    await settings.turn(isOn: true);
    await pumpEventQueue(times: 100);
    expect(phone.calls, contains('ask'));
    expect(phone.minute, 8 * 60);
    expect(told().first, '0 1 plant to look after | Balcony: Tulsi');
    expect(told()[1], '1 1 plant to look after | Balcony: Tulsi');
    expect(told()[2], '2 2 plants to look after | Balcony: Tulsi. Aloe');
    expect(told().last, startsWith('14 How is everyone?'));
    // One a day at most.
    expect({for (final note in phone.notes!) note.day}, hasLength(15));
  });

  test('plants write with their own face, and take turns', () async {
    final tulsi = await add('Tulsi', ago: 3);
    await add('Red rose', ago: 3);
    await store.addPhoto(
      tulsi,
      PlantPhoto(id: 'p', takenOn: monday, file: 'p.jpg', thumbnail: 's.jpg'),
    );
    final app = await start();
    await app.read(reminderSettingsProvider.notifier).turn(isOn: true);
    await pumpEventQueue(times: 100);
    final faces = {
      for (final note in phone.notes!.take(4))
        (note.picture, note.photo != null),
    };
    expect(faces, {('herb', true), ('rose', false)});
    // On the card, the other one is seen and not named in the words.
    for (final note in phone.notes!.take(4)) {
      expect(note.line, isNot(contains('would like')));
      expect(note.others.single.picture, isNot(note.picture));
      expect(note.more, endsWith(', too'));
    }
    expect(
      {for (final note in phone.notes!) '${note.title} ${note.text}'}.length,
      greaterThan(7),
    );
  });

  test('what is done takes its reminder back, and Undo brings it', () async {
    final id = await add('Tulsi', ago: 3);
    final app = await start();
    await app.read(reminderSettingsProvider.notifier).turn(isOn: true);
    await pumpEventQueue(times: 100);
    expect(told().first, startsWith('0 '));
    final ids = await store.record([
      (plantId: id, care: CareKind.water, event: CareEvent.done(monday)),
    ]);
    await pumpEventQueue(times: 100);
    expect(told().first, startsWith('3 '));
    await store.undo(ids);
    await pumpEventQueue(times: 100);
    expect(told().first, startsWith('0 '));
  });

  test('is not told twice, and follows a new time', () async {
    await add('Tulsi', ago: 1);
    final app = await start();
    final settings = app.read(reminderSettingsProvider.notifier);
    await settings.turn(isOn: true);
    await pumpEventQueue(times: 100);
    final before = phone.calls.length;
    await store.addSpace('Kitchen', SpaceKind.indoor);
    await pumpEventQueue(times: 100);
    expect(phone.calls, hasLength(before));
    await settings.setTime(19 * 60 + 30);
    await pumpEventQueue(times: 100);
    expect(phone.minute, 19 * 60 + 30);
  });

  test('turned off, or without plants, everything is taken back', () async {
    final id = await add('Tulsi', ago: 1);
    final app = await start();
    final settings = app.read(reminderSettingsProvider.notifier);
    await settings.turn(isOn: true);
    await pumpEventQueue(times: 100);
    await store.removePlant(id);
    await pumpEventQueue(times: 100);
    expect(phone.notes, isNull);
    await store.restorePlant(id);
    await pumpEventQueue(times: 100);
    expect(phone.notes, isNotNull);
    await settings.turn(isOn: false);
    await pumpEventQueue(times: 100);
    expect(phone.notes, isNull);
  });

  test('many plants do not make an endless text', () async {
    for (var i = 0; i < 9; i++) {
      await add('Plant $i', ago: 3);
    }
    final app = await start();
    final settings = app.read(reminderSettingsProvider.notifier);
    await settings.setPlain(isPlain: true);
    await settings.turn(isOn: true);
    await pumpEventQueue(times: 100);
    expect(
      told().first,
      '0 9 plants to look after | Plant 0, Plant 1, Plant 2, Plant 3, '
      'Plant 4, Plant 5 and 3 more',
    );
  });

  test('damaged settings fall back', () {
    for (final odd in [
      null,
      4,
      {'on': 'yes', 'minute': 9999, 'answered': 3},
    ]) {
      final read = ReminderSettings.fromStored(odd);
      expect((read.isOn, read.minuteOfDay, read.answeredOn), (null, 480, null));
    }
  });
}
