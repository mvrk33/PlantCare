import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/db/tables.dart' show RuleMode;
import 'package:plantcare/data/plant_store.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/domain/milestone.dart';

void main() {
  final today = CalendarDay(2027, 1, 20);
  late AppDatabase db;
  late PlantStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = PlantStore(db);
  });
  tearDown(() => db.close());

  Future<String> add(
    String name, {
    String? spaceId,
    CareRule? rule,
    CareRule? feed,
    CalendarDay? lastWatered,
  }) async {
    final id = PlantStore.newId();
    await store.savePlant(
      id: id,
      name: name,
      today: today,
      spaceId: spaceId,
      lastWatered: lastWatered,
      rules: {
        CareKind.water: rule ?? CheckRule(Dryness.surface),
        CareKind.feed: ?feed,
      },
    );
    return id;
  }

  test(
    'recording milestones keeps free text and avoids same-day duplicates',
    () async {
      final id = PlantStore.newId();
      const note = 'Kitchen\n[Milestone] 2027-02-30: First flower';
      await store.savePlant(
        id: id,
        name: 'Rose',
        rules: {},
        today: today,
        notes: note,
      );
      final flower = Milestone(today, MilestoneKind.flower);
      final leaf = Milestone(today, MilestoneKind.leaf);
      expect(await store.addMilestone(id, flower), isTrue);
      expect(await store.addMilestone(id, flower), isFalse);
      expect(await store.addMilestone(id, leaf), isTrue);
      final plant = (await store.readGarden()).plant(id)!;
      expect(plant.notes, '$note\n${flower.line}\n${leaf.line}');
      expect(
        plant.notes
            .split('\n')
            .map(Milestone.parse)
            .whereType<Milestone>()
            .map((m) => m.kind),
        [flower.kind, leaf.kind],
      );
    },
  );

  test('keeps everything about a plant', () async {
    final space = await store.addSpace(' Balcony ', SpaceKind.outdoor);
    final id = PlantStore.newId();
    await store.savePlant(
      id: id,
      name: ' Tulsi ',
      today: today,
      spaceId: space,
      scientificName: 'Ocimum tenuiflorum',
      acquiredOn: today + -400,
      notes: 'From Amma',
      lastWatered: today + -2,
      rules: {CareKind.water: CheckRule(Dryness.surface)},
    );
    final garden = await store.readGarden();
    final plant = garden.plants.single;
    expect(garden.space(plant.spaceId)?.name, 'Balcony');
    expect(garden.space(plant.spaceId)?.kind, SpaceKind.outdoor);
    expect(
      (plant.name, plant.scientificName, plant.acquiredOn, plant.notes),
      ('Tulsi', 'Ocimum tenuiflorum', today + -400, 'From Amma'),
    );
    expect(plant.lastDone(CareKind.water), today + -2);
  });

  test('keeps every kind of rule', () async {
    for (final rule in [
      WeekdayRule({1, 4, 7}),
      IntervalRule(4, 5, 6),
      for (final dryness in Dryness.values) CheckRule(dryness),
    ]) {
      final id = await add('Plant', rule: rule);
      final read = (await store.readGarden())
          .plant(id)!
          .rules[CareKind.water]!
          .rule;
      expect(read.runtimeType, rule.runtimeType);
      expect(read.after(today), rule.after(today));
    }
  });

  test('a plant that moves from a pot to the ground learns anew', () async {
    final id = PlantStore.newId();
    Future<void> save(GrowsIn growsIn, CalendarDay day) => store.savePlant(
      id: id,
      name: 'Hibiscus',
      today: day,
      growsIn: growsIn,
      rules: {CareKind.water: growsIn.firstRule(Dryness.surface)},
    );
    Future<Plant> read() async => (await store.readGarden()).plants.single;
    double days(Plant plant) =>
        (plant.currentRule(CareKind.water)! as CheckRule).days;

    await save(GrowsIn.pot, today);
    await store.record([
      for (var i = 0; i < 6; i++)
        (
          plantId: id,
          care: CareKind.water,
          event: CareEvent.done(today + 3 * i, soil: Soil.veryDry),
        ),
    ]);
    final learned = days(await read());
    expect(learned, lessThan(3.5));
    // A new name changes nothing about that.
    await save(GrowsIn.pot, today + 15);
    expect(days(await read()), learned);

    await save(GrowsIn.ground, today + 15);
    final moved = await read();
    expect(moved.growsIn, GrowsIn.ground);
    expect(days(moved), 6);
    expect(moved.history, hasLength(6));
    expect(moved.lastDone(CareKind.water), today + 15);
  });

  test(
    'changing a plant keeps its history, and a new rule starts again',
    () async {
      final id = await add('Fern', feed: IntervalRule(34, 42, 50));
      await store.record([
        (
          plantId: id,
          care: CareKind.water,
          event: CareEvent.done(today, soil: Soil.dry),
        ),
      ]);
      await store.savePlant(
        id: id,
        name: 'Big fern',
        today: today + 10,
        rules: {CareKind.water: IntervalRule(2, 3, 4)},
      );
      final plant = (await store.readGarden()).plants.single;
      expect(plant.name, 'Big fern');
      expect(plant.history, hasLength(1));
      expect(plant.rules.keys, [CareKind.water]);
      // Another rule starts again.
      expect(plant.rules[CareKind.water]!.startsOn, today + 10);
    },
  );

  test('an empty name changes nothing', () async {
    await expectLater(add('  '), throwsArgumentError);
    expect((await store.readGarden()).plants, isEmpty);
  });

  test('care can be entered and undone', () async {
    final id = await add('Fern');
    final ids = await store.record([
      (plantId: id, care: CareKind.water, event: CareEvent.stillMoist(today)),
      (
        plantId: id,
        care: CareKind.water,
        event: CareEvent.postponed(today, today + 3),
      ),
    ]);
    final history = (await store.readGarden()).plants.single.history;
    expect(history.map((entry) => entry.event.action), [
      CareAction.stillMoist,
      CareAction.postponed,
    ]);
    expect(history.last.event.until, today + 3);
    await store.undo(ids);
    expect((await store.readGarden()).plants.single.history, isEmpty);
    await store.redo(ids);
    expect((await store.readGarden()).plants.single.history, hasLength(2));
  });

  test('care for an unknown plant is refused as a whole', () async {
    final id = await add('Fern');
    await expectLater(
      store.record([
        (plantId: id, care: CareKind.water, event: CareEvent.done(today)),
        (plantId: 'x', care: CareKind.water, event: CareEvent.done(today)),
      ]),
      throwsA(anything),
    );
    expect((await store.readGarden()).plants.single.history, isEmpty);
  });

  test('spaces keep their order, and plants survive their space', () async {
    final a = await store.addSpace('A', SpaceKind.indoor);
    final b = await store.addSpace('B', SpaceKind.indoor);
    final c = await store.addSpace('C', SpaceKind.covered);
    await store.orderSpaces([c, a, b]);
    final moved = await add('Moved', spaceId: a);
    final left = await add('Left', spaceId: b);
    await store.removeSpace(a, moveTo: c);
    await store.removeSpace(b);
    final garden = await store.readGarden();
    expect(garden.spaces.map((space) => space.name), ['C']);
    expect(garden.plant(moved)!.spaceId, c);
    expect(garden.plant(left)!.spaceId, isNull);
  });

  test('a deleted plant can come back, with its history', () async {
    final id = await add('Fern', lastWatered: today);
    await store.removePlant(id);
    expect((await store.readGarden()).plants, isEmpty);
    await store.restorePlant(id);
    expect((await store.readGarden()).plants.single.history, hasLength(1));
  });

  test('tidying up forgets only what was removed long ago', () async {
    final kept = await add('Kept');
    final gone = await add('Gone', lastWatered: today);
    for (final (plant, name) in [(kept, 'k'), (gone, 'g')]) {
      await store.addPhoto(
        plant,
        PlantPhoto(
          id: name,
          takenOn: today,
          file: '$name.jpg',
          thumbnail: '${name}_small.jpg',
        ),
      );
    }
    await store.removePlant(gone);
    expect(await store.tidy(), hasLength(4));
    final later = DateTime.now().add(const Duration(days: 31));
    expect(await store.tidy(now: later), {'k.jpg', 'k_small.jpg'});
    expect(await db.select(db.careEvents).get(), isEmpty);
    expect((await store.readGarden()).plants.single.name, 'Kept');
  });

  test('preferences are kept, and damaged ones fall back', () async {
    await store.savePreferences(
      const PlanPreferences(
        closeness: Closeness.fewerDays,
        blockedWeekdays: {2, 4},
        isGrouped: false,
      ),
    );
    var read = await store.readPreferences();
    expect(read.closeness, Closeness.fewerDays);
    expect(read.blockedWeekdays, {2, 4});
    expect(read.isGrouped, isFalse);
    for (final value in [
      'x',
      '[]',
      jsonEncode({
        'closeness': 'new',
        'blocked': [9, 'a'],
      }),
    ]) {
      await db
          .into(db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(key: 'plan', value: value),
          );
      read = await store.readPreferences();
      expect(read.closeness, Closeness.balanced);
      expect(read.blockedWeekdays, isEmpty);
    }
  });

  test('watching tells every change, also one while reading', () async {
    final counts = <int>[];
    final watching = store.watchGarden().listen(
      (garden) => counts.add(garden.plants.length),
    );
    for (var i = 0; i < 5; i++) {
      await add('Plant $i');
    }
    await pumpEventQueue();
    expect(counts.last, 5);
    await watching.cancel();
  });

  group('on disk', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('plantcare'));
    tearDown(() => folder.deleteSync(recursive: true));

    test('data survives a restart', () async {
      final file = File('${folder.path}/plants.sqlite');
      final first = AppDatabase.file(file);
      await PlantStore(first).addSpace('Balcony', SpaceKind.outdoor);
      await first.close();
      final second = AppDatabase.file(file);
      final garden = await PlantStore(second).readGarden();
      expect(garden.spaces.single.name, 'Balcony');
      await second.close();
    });

    test('data of a newer app, or damaged data, is not touched', () async {
      final newer = File('${folder.path}/newer.sqlite');
      final first = AppDatabase.file(newer);
      await PlantStore(first).addSpace('Balcony', SpaceKind.outdoor);
      await first.customStatement('PRAGMA user_version = 99');
      await first.close();
      final damaged = File('${folder.path}/damaged.sqlite')
        ..writeAsStringSync('no database ' * 500);
      for (final file in [newer, damaged]) {
        final before = file.readAsBytesSync();
        final db = AppDatabase.file(file);
        await expectLater(PlantStore(db).readGarden(), throwsA(anything));
        await db.close();
        expect(file.readAsBytesSync(), before);
      }
    });
  });

  test('500 plants with 20,000 entries are read and planned quickly', () async {
    final random = Random(1);
    await db.batch((batch) {
      for (var p = 0; p < 500; p++) {
        batch.insert(
          db.plants,
          PlantsCompanion.insert(
            id: 'p$p',
            name: 'Plant $p',
            status: PlantStatus.alive,
            growsIn: GrowsIn.pot,
          ),
        );
        batch.insert(
          db.careRules,
          CareRulesCompanion.insert(
            id: 'r$p',
            plantId: 'p$p',
            care: CareKind.water,
            mode: RuleMode.check,
            dryness: const Value(Dryness.surface),
            startDays: const Value(6),
            startsOn: today + -300,
          ),
        );
        for (var e = 0; e < 40; e++) {
          batch.insert(
            db.careEvents,
            CareEventsCompanion.insert(
              id: 'e$p-$e',
              plantId: 'p$p',
              care: CareKind.water,
              action: CareAction.done,
              happenedOn: today + (-7 * e - random.nextInt(5)),
              soil: const Value(Soil.dry),
            ),
          );
        }
      }
    });
    final watch = Stopwatch()..start();
    final garden = await store.readGarden();
    final reading = watch.elapsedMilliseconds;
    garden.plan(today, const PlanPreferences());
    // ignore: avoid_print
    print(
      '500 plants: read in $reading ms, planned in '
      '${watch.elapsedMilliseconds - reading} ms',
    );
    expect(watch.elapsedMilliseconds, lessThan(3000));
  });
}
