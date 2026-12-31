import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plantcare/app/app.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/state/providers.dart';

void main() {
  final monday = CalendarDay(2027, 1, 4);
  late AppDatabase db;
  late PlantStore store;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = PlantStore(db);
    now = DateTime(2027, 1, 4, 9);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester tester, {bool isTall = true}) async {
    addTearDown(db.close);
    if (isTall) {
      // Lists only build what is in sight.
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          storeProvider.overrideWithValue(store),
          photoFilesProvider.overrideWithValue(
            PhotoFiles(Directory('no-such-folder')),
          ),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const PlantCarePages(),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await settle(tester);
  }

  Future<String> add(
    String name, {
    int? wateredAgo,
    CareRule? rule,
    bool isFed = false,
    String? spaceId,
  }) async {
    final id = PlantStore.newId();
    await store.savePlant(
      id: id,
      name: name,
      today: monday + -100,
      spaceId: spaceId,
      lastWatered: wateredAgo == null ? null : monday + -wateredAgo,
      rules: {
        CareKind.water: rule ?? CheckRule(Dryness.surface),
        if (isFed) CareKind.feed: IntervalRule(34, 42, 50),
      },
    );
    return id;
  }

  Future<List<HistoryEntry>> history(String id) async =>
      (await store.readGarden()).plant(id)!.history;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.tap(finder.first);
    await settle(tester);
  }

  testWidgets('the first plant needs only a name', (tester) async {
    await start(tester);
    expect(find.text('Add your first plant'), findsOneWidget);
    await tap(tester, find.text('Add a plant'));
    await tap(tester, find.text('Save'));
    expect(find.text('Give your plant a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Tulsi');
    await tap(tester, find.text('Save'));
    expect(find.text('plant to look after'), findsOneWidget);
    expect(find.text('Tulsi'), findsWidgets);
    expect(find.text('First check.'), findsOneWidget);
  });

  testWidgets('a plant in water is asked for fresh water, not for its soil', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Add a plant'));
    await tester.enterText(find.byType(TextField).first, 'Money plant');
    await tap(tester, find.text('In water'));
    expect(find.text('When to water'), findsNothing);
    await tap(tester, find.text('Save'));
    expect(find.text('Still moist'), findsNothing);
    await tap(tester, find.text('Fresh water given'));
    expect(find.text('Fresh water'), findsOneWidget);
    final plant = (await store.readGarden()).plants.single;
    expect(plant.growsIn, GrowsIn.water);
    expect(plant.currentRule(CareKind.water)!.after(monday).ideal, monday + 7);
  });

  testWidgets('moist soil means no water, and can be undone', (tester) async {
    final id = await add('Fern', wateredAgo: 4);
    await start(tester);
    await tap(tester, find.text('Still moist'));
    expect((await history(id)).last.event.action, CareAction.stillMoist);
    expect(find.text('Still moist, no water'), findsOneWidget);
    expect(find.text('All plants are fine until tomorrow'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(await history(id), hasLength(1));
    expect(find.text('plant to look after'), findsOneWidget);
  });

  testWidgets('fertiliser is entered with the water, unless refused', (
    tester,
  ) async {
    final a = await add('Aloe', wateredAgo: 4, isFed: true);
    final b = await add('Basil', wateredAgo: 4, isFed: true);
    await start(tester);
    expect(find.text('plants to look after'), findsOneWidget);
    await tap(tester, find.text('Dry, watered'));
    expect((await history(a)).map((entry) => entry.care), [
      CareKind.water,
      CareKind.water,
      CareKind.feed,
    ]);
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, find.text('Dry, watered'));
    expect(
      (await history(b)).map((entry) => entry.care),
      everyElement(CareKind.water),
    );
  });

  testWidgets('a whole room at once', (tester) async {
    final space = await store.addSpace('Balcony', SpaceKind.outdoor);
    final ids = [
      for (var i = 0; i < 4; i++)
        await add('Plant $i', wateredAgo: 4, spaceId: space),
    ];
    await start(tester);
    expect(find.text('Balcony'), findsOneWidget);
    await tap(tester, find.text('Still moist'));
    await tap(tester, find.text('Rest watered'));
    final actions = [
      for (final id in ids) (await history(id)).last.event.action,
    ];
    expect(actions.where((a) => a == CareAction.stillMoist), hasLength(1));
    expect(actions.where((a) => a == CareAction.done), hasLength(3));
    await tap(tester, find.text('Undo'));
    expect(find.text('plants to look after'), findsOneWidget);
  });

  testWidgets('the next morning brings a new day', (tester) async {
    await add('Fern', wateredAgo: 3);
    await start(tester);
    expect(find.text('All plants are fine until tomorrow'), findsOneWidget);
    now = DateTime(2027, 1, 5, 7);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('plant to look after'), findsOneWidget);
  });

  testWidgets('a plant that cannot wait is named', (tester) async {
    await add('Fern', wateredAgo: 2, rule: IntervalRule(2, 2, 2));
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Mon'));
    await tap(tester, find.text('Today'));
    expect(
      find.text('Fern needs care today. Your days do not cover it.'),
      findsOneWidget,
    );
  });

  testWidgets('a plant can be found, changed and deleted', (tester) async {
    await add('Fern', wateredAgo: 1);
    await add('Aloe', wateredAgo: 1);
    await start(tester);
    await tap(tester, find.text('Plants'));
    await tester.enterText(find.byType(TextField), 'fer');
    await settle(tester);
    expect(find.text('Aloe'), findsNothing);
    await tap(tester, find.text('Fern'));
    expect(find.textContaining('to the next look'), findsOneWidget);
    await tap(tester, find.byTooltip('Change'));
    await tester.enterText(find.byType(TextField).first, 'Big fern');
    await tap(tester, find.text('Save'));
    expect(find.text('Big fern'), findsWidgets);
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Delete'));
    await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect((await store.readGarden()).plants.single.name, 'Aloe');
    await tap(tester, find.text('Undo'));
    expect((await store.readGarden()).plants, hasLength(2));
  });

  testWidgets('data that cannot be opened is explained, not replaced', (
    tester,
  ) async {
    addTearDown(db.close);
    var tries = 0;
    await tester.pumpWidget(
      PlantCareApp(
        open: () async {
          tries++;
          throw const NewerDatabaseException(9, 1);
        },
      ),
    );
    await settle(tester);
    expect(find.text('Your plants could not be opened'), findsOneWidget);
    await tap(tester, find.text('Try again'));
    expect(tries, 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('every page fits a small phone with large text, '
        '${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final space = await store.addSpace(
        'The balcony behind the kitchen',
        SpaceKind.covered,
      );
      for (final name in ['A fern with quite a long name', 'Aloe']) {
        await add(name, wateredAgo: 4, spaceId: space, isFed: true);
      }
      await start(tester, isTall: false);
      expect(tester.takeException(), isNull, reason: 'Today');
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
      final router = GoRouterFinder.of(tester);
      for (final path in [
        '/plants',
        '/plant/new',
        '/plant/${(await store.readGarden()).plants.first.id}',
        '/plant/${(await store.readGarden()).plants.first.id}/edit',
        '/spaces',
        '/settings',
      ]) {
        router.go(path);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: path);
        for (final list in find.byType(Scrollable).evaluate().toList()) {
          if (!list.mounted) continue;
          final state = (list as StatefulElement).state as ScrollableState;
          if (state.axisDirection != AxisDirection.down) continue;
          state.position.jumpTo(state.position.maxScrollExtent);
        }
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$path, at its end');
      }
    });
  }
}

abstract final class GoRouterFinder {
  static GoRouter of(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
          as GoRouter;
}
