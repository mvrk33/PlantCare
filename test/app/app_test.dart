import 'dart:io';

import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plantcare/app/app.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/backup/backups.dart';
import 'package:plantcare/data/backup/sealed_file.dart';
import 'package:plantcare/data/device_memory.dart';
import 'package:plantcare/data/phone_files.dart';
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/ui/pictures.dart';
import 'package:plantcare/state/outlook.dart';
import 'package:plantcare/state/providers.dart';
import 'package:plantcare/state/cloud.dart';
import 'package:plantcare/state/reminders.dart';
import 'package:plantcare/state/species.dart';
import 'package:plantcare/state/updates.dart';

import '../data/updates/fake_installer.dart';
import '../data/updates/fake_updates.dart';
import '../fake_library.dart';
import '../state/fake_scheduler.dart';

void main() {
  final monday = CalendarDay(2027, 1, 4);
  late AppDatabase db;
  late PlantStore store;
  late DateTime now;
  late Directory folder;
  late FakePhoneFiles phone;
  late FakeScheduler scheduler;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = PlantStore(db);
    now = DateTime(2027, 1, 4, 9);
    folder = Directory.systemTemp.createTempSync('plantcare');
    phone = FakePhoneFiles(folder);
    scheduler = FakeScheduler();
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(
    WidgetTester tester, {
    bool isTall = true,
    bool isAskedAlready = true,
    bool isFirst = false,
    _SetupCloud? cloud,
  }) async {
    if (!isFirst) await DeviceMemory(db).write('nameLanguage', 'none');
    addTearDown(db.close);
    if (isAskedAlready) {
      await DeviceMemory(db).write('reminders', {'on': false});
    }
    if (isTall) {
      // Lists only build what is in sight.
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final photos = PhotoFiles(Directory('${folder.path}/photos'));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          storeProvider.overrideWithValue(store),
          photoFilesProvider.overrideWithValue(photos),
          backupsProvider.overrideWithValue(
            Backups(
              db,
              photos,
              work: Directory('${folder.path}/work'),
              home: folder,
              cost: const PasswordCost(memoryKib: 64, passes: 1),
            ),
          ),
          deviceMemoryProvider.overrideWithValue(DeviceMemory(db)),
          phoneFilesProvider.overrideWithValue(phone),
          if (cloud != null) ...[
            cloudAccountProvider.overrideWith((_) => _ConfiguredAccount()),
            cloudUserProvider.overrideWith((_) => Stream<User?>.value(null)),
            cloudControllerProvider.overrideWith(() => cloud),
          ],
          // Large files are read in an isolate, for which time must pass.
          speciesProvider.overrideWith((ref) => readLibrary()),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          runApartProvider.overrideWithValue(<T>(work) async => work()),
          updateInstallerProvider.overrideWithValue(FakeInstaller(folder)),
          updateFeedProvider.overrideWithValue(
            FakeUpdateFeed([releaseOf('9.0.0')]),
          ),
          updateDownloadProvider.overrideWithValue(FakeUpdateDownload()),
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
    expect(find.text('Check the soil today'), findsOneWidget);
  });

  testWidgets('a plant in water is asked for fresh water, not for its soil', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Add a plant'));
    await tester.enterText(find.byType(TextField).first, 'Money plant');
    await tap(tester, find.text('Water'));
    expect(find.text('When to water'), findsNothing);
    await tap(tester, find.text('Save'));
    expect(find.text('Still moist'), findsNothing);
    await tap(tester, find.text('Fresh water given'));
    expect(find.text('Fresh water'), findsOneWidget);
    final plant = (await store.readGarden()).plants.single;
    expect(plant.growsIn, GrowsIn.water);
    expect(plant.currentRule(CareKind.water)!.after(monday).ideal, monday + 7);
  });

  testWidgets('a name brings its care along', (tester) async {
    await start(tester);
    await tap(tester, find.text('Add a plant'));
    await tester.enterText(find.byType(TextField).first, 'aloe');
    await settle(tester);
    await tap(tester, find.textContaining('Aloe vera'));
    expect(find.text('What it needs'), findsOneWidget);
    expect(find.text('Water quality'), findsNothing);
    expect(find.textContaining('upsets the stomach'), findsOneWidget);
    await tap(tester, find.text('More care details'));
    expect(find.text('Water quality'), findsOneWidget);
    await tap(tester, find.text('Save'));
    final plant = (await store.readGarden()).plants.single;
    expect(plant.scientificName, 'Aloe vera');
    expect(
      (plant.rules[CareKind.water]!.rule as CheckRule).dryness,
      Dryness.full,
    );
    await tap(tester, find.text('Plants'));
    await tap(tester, find.text(plant.name));
    expect(find.textContaining(' likes'), findsOneWidget);
    expect(find.text('Full care guide'), findsOneWidget);
    expect(find.textContaining('upsets the stomach'), findsOneWidget);
  });

  testWidgets('the page of a plant tells when it was and will be cared for', (
    tester,
  ) async {
    final id = await add('Fern', wateredAgo: 4, isFed: true);
    await start(tester);
    GoRouterFinder.of(tester).go('/plant/$id');
    await settle(tester);
    expect(find.text('Check the soil today'), findsOneWidget);
    expect(find.textContaining('4 days ago'), findsOneWidget);
    expect(find.text('With the next water'), findsOneWidget);
    await tap(tester, find.text('Still moist'));
    expect((await history(id)).last.event.action, CareAction.stillMoist);
    expect(find.text('Still moist'), findsNothing);
    await tap(tester, find.text('Watered now'));
    expect((await history(id)).last.event.action, CareAction.done);
    expect(find.text('Check the soil today'), findsNothing);
  });

  testWidgets(
    'season ranges span New Year and milestones work without a match',
    (tester) async {
      final id = await add('My plant');
      await start(tester);
      final router = GoRouterFinder.of(tester);
      router.go('/guide/mangifera-indica');
      await settle(tester);
      expect(find.text('Flowers: December to March'), findsOneWidget);
      expect(find.text('Fruit: March to June'), findsOneWidget);
      router.go('/plant/$id');
      await settle(tester);
      expect(find.textContaining('No guide match'), findsOneWidget);
      await tap(tester, find.text('Record milestone'));
      await tap(tester, find.text('First flower'));
      await tap(tester, find.text('OK'));
      final plant = (await store.readGarden()).plant(id)!;
      expect(plant.notes, contains('[Milestone] 2027-01-04: First flower'));
      expect(
        find.textContaining('First flower  Today', findRichText: true),
        findsOneWidget,
      );
      expect(plant.history, isEmpty);
    },
  );

  testWidgets('sorts the plants of today by the water they take', (
    tester,
  ) async {
    for (final (name, kind) in [
      ('Mamidi', 'Mangifera indica'),
      ('Jama', 'Psidium guajava'),
      ('Mani plant', 'Epipremnum aureum'),
    ]) {
      await store.savePlant(
        id: PlantStore.newId(),
        name: name,
        today: monday,
        scientificName: kind,
        rules: {CareKind.water: CheckRule(Dryness.surface)},
      );
    }
    await start(tester);
    await tap(tester, find.text('Which water do you have?'));
    await tap(tester, find.text('Bore water'));
    await tester.enterText(find.byType(TextField), '900');
    await tap(tester, find.text('Save'));
    expect(find.text('Which water for whom'), findsOneWidget);
    String line(String start) => tester
        .widgetList<Text>(find.byType(Text))
        .map((one) => one.textSpan?.toPlainText() ?? '')
        .firstWhere((one) => one.startsWith(start));
    expect(line('Rain or RO water:'), contains('Mamidi'));
    expect(line('Bore water:'), contains('Jama'));
    expect(line('Bore water, but watch'), contains('Mani plant'));
    // Also said beside the plant itself.
    expect(find.text('Rain or RO water'), findsOneWidget);
    await tap(tester, find.text('Mamidi'));
    expect(
      find.textContaining('Better not your bore water', findRichText: true),
      findsOneWidget,
    );
    GoRouterFinder.of(tester).go('/settings');
    await settle(tester);
    expect(find.text('Bore water, TDS 900'), findsOneWidget);
  });

  testWidgets(
    'starts without an account in one tap and supports plant names in Settings',
    (tester) async {
      await start(tester, isFirst: true);
      expect(find.text('Know when to water'), findsOneWidget);
      await tap(tester, find.text('Start without an account'));
      expect(find.text('Add your first plant'), findsOneWidget);
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Plant names'));
      await tap(tester, find.textContaining('Telugu'));
      expect(find.text('Tulasi'), findsOneWidget);
      await tap(tester, find.text('Save'));
      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Add a plant'));
      // The names have the page for themselves while the keyboard is open.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(tester);
      expect(find.text('Often grown at home'), findsOneWidget);
      expect(find.text('When to water'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'Tul');
      await settle(tester);
      expect(find.text('Holy basil · Ocimum tenuiflorum'), findsOneWidget);
      await tap(tester, find.text('Tulasi'));
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        find.byWidgetPredicate(
          (one) =>
              one is PlantPicture && (one.example ?? '').contains('ocimum'),
        ),
        findsOneWidget,
      );
      expect(find.text('About every 4 days'), findsOneWidget);
      expect(find.text('When to water'), findsNothing);
      await tap(tester, find.text('Change watering'));
      await tap(tester, find.text('Every few days'));
      // Made together with the plant.
      expect(find.text('Place'), findsNothing);
      await tap(tester, find.text('Place and date (optional)'));
      await tap(tester, find.text('Place'));
      await tap(tester, find.text('Balcony'));
      await tap(tester, find.text('Date acquired'));
      await tap(tester, find.text('Today').last);
      // It opens and folds.
      expect(find.text('Notes'), findsNothing);
      await tap(tester, find.text('More'));
      expect(find.text('Notes'), findsOneWidget);
      await tap(tester, find.text('More'));
      expect(find.text('Notes'), findsNothing);
      expect((await store.readGarden()).spaces, isEmpty);
      await tap(tester, find.text('Save'));
      final garden = await store.readGarden();
      expect(garden.plants.single.name, 'Tulasi');
      expect(garden.plants.single.acquiredOn, monday);
      expect(garden.plants.single.spaceId, garden.spaces.single.id);
      final rule = garden.plants.single.rules[CareKind.water]!.rule;
      expect((rule as IntervalRule).ideal, 4);
      await tap(tester, find.text('Settings'));
      expect(find.text('Telugu, in English letters'), findsOneWidget);
      await tap(tester, find.text('Plant names'));
      await tap(tester, find.text('తెలుగు'));
      await tap(tester, find.text('Save'));
      expect(find.text('Telugu, in its own letters'), findsOneWidget);
      await tap(tester, find.text('Plants'));
      await tap(tester, find.byTooltip('Plant guide'));
      await tester.enterText(find.byType(TextField), 'tulsi');
      await settle(tester);
      expect(find.text('తులసి'), findsOneWidget);
    },
  );

  testWidgets('own words in a name are kept', (tester) async {
    await start(tester);
    await tap(tester, find.text('Add a plant'));
    await tester.enterText(find.byType(TextField).first, 'Tulsi by the door');
    await settle(tester);
    await tap(tester, find.textContaining('Ocimum tenuiflorum'));
    await tap(tester, find.text('Save'));
    final plant = (await store.readGarden()).plants.single;
    expect(plant.name, 'Tulsi by the door');
    expect(plant.scientificName, 'Ocimum tenuiflorum');
  });

  testWidgets('the guide is searched, filtered and added from', (tester) async {
    await start(tester);
    await tap(tester, find.text('Plants'));
    await tap(tester, find.text('Look in the plant guide'));
    await tester.enterText(find.byType(TextField), 'mogra');
    await settle(tester);
    expect(find.text('Jasminum sambac'), findsOneWidget);
    await tap(tester, find.text('In water'));
    expect(find.text('Not in the guide yet'), findsOneWidget);
    await tap(tester, find.text('In water'));
    await tap(tester, find.text('Jasminum sambac'));
    expect(find.textContaining('A plant expert has'), findsOneWidget);
    await tap(tester, find.text('Add to my plants'));
    await tap(tester, find.text('Save'));
    expect(
      (await store.readGarden()).plants.single.scientificName,
      'Jasminum sambac',
    );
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
    await tap(tester, find.text('I watered it'));
    expect((await history(a)).map((entry) => entry.care), [
      CareKind.water,
      CareKind.water,
      CareKind.feed,
    ]);
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, find.text('I watered it'));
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
    await tap(tester, find.text('Your plant days'));
    await tap(tester, find.text('Mon'));
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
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
    expect(find.textContaining('to the next soil check'), findsOneWidget);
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

  /// Lets files and isolates do their work, for which time must really pass.
  Future<void> work(WidgetTester tester, bool Function() isDone) async {
    for (var i = 0; i < 200 && !isDone(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);
    expect(isDone(), isTrue);
  }

  bool sees(String text) => find.text(text).evaluate().isNotEmpty;

  testWidgets('first launch opens the selected backup at its password', (
    tester,
  ) async {
    await add('Fern');
    final backups = Backups(
      db,
      PhotoFiles(Directory('${folder.path}/photos')),
      work: Directory('${folder.path}/work'),
      home: folder,
      cost: const PasswordCost(memoryKib: 64, passes: 1),
    );
    await tester.runAsync(() async {
      final file = await backups.make('monsoon garden', today: monday);
      await phone.save(
        file.path,
        name: 'garden.plantcare',
        type: 'application/octet-stream',
      );
      await backups.eraseEverything();
    });

    await start(tester, isFirst: true);
    await tap(tester, find.text('I have a backup file'));
    expect(find.text('Choose the file'), findsNothing);
    await tester.enterText(find.byType(TextField), 'monsoon garden');
    await tap(tester, find.text('Open'));
    await work(tester, () => sees('Restore'));
    expect((await store.readGarden()).plants, isEmpty);

    await tap(tester, find.text('Restore'));
    await work(tester, () => sees('Today'));
    expect((await store.readGarden()).plants.single.name, 'Fern');
    expect(find.text('Know when to water'), findsNothing);
  });

  testWidgets(
    'Google on first launch opens cloud restore directly and can retry',
    (tester) async {
      final cloud = _SetupCloud();
      await start(tester, isFirst: true, cloud: cloud);
      await tap(tester, find.text('Continue with Google'));
      expect(find.text('Your saved garden was found'), findsOneWidget);
      expect(cloud.restores, 0);

      await tap(tester, find.text('Restore and sync'));
      expect(find.textContaining('could not finish syncing'), findsOneWidget);
      await tap(tester, find.text('Restore and sync'));
      expect(find.text('Add your first plant'), findsOneWidget);
      expect(cloud.restores, 2);
    },
  );

  testWidgets(
    'email on first launch opens sign-in directly at large text sizes',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, isFirst: true, isTall: false, cloud: _SetupCloud());

      await tap(tester, find.text('Continue with email'));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('Create an account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a private export can be cancelled before saving', (
    tester,
  ) async {
    await add('Fern');
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Export'));
    expect(find.textContaining('Anyone with this file'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(find.text('Export anyway'), findsNothing);
    expect(find.text('The export is saved'), findsNothing);
  });

  testWidgets('a backup is made, and brings everything back', (tester) async {
    await add('Fern', wateredAgo: 1);
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Make a backup'));
    await tester.enterText(find.byType(TextField).first, 'monsoon');
    await tap(tester, find.text('Make the backup'));
    expect(find.textContaining('Use at least'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'monsoon garden');
    await tester.enterText(find.byType(TextField).last, 'monsoon gardem');
    await tap(tester, find.text('Make the backup'));
    expect(find.text('The two passwords are not the same.'), findsOneWidget);
    expect(phone.saved, isNull);
    await tester.enterText(find.byType(TextField).last, 'monsoon garden');
    await tap(tester, find.text('Make the backup'));
    await work(tester, () => phone.saved != null && sees('Restore a backup'));
    expect(phone.name, 'plantcare-2027-01-04.plantcare');
    expect(find.textContaining('Last backup: today'), findsOneWidget);

    await tap(tester, find.text('Delete everything'));
    await tap(tester, find.widgetWithText(FilledButton, 'Delete everything'));
    await work(tester, () => sees('Everything is deleted'));
    expect((await store.readGarden()).plants, isEmpty);

    await tap(tester, find.text('Restore a backup'));
    await tap(tester, find.text('Choose the file'));
    await work(tester, () => sees('Open'));
    await tester.enterText(find.byType(TextField), 'wrong one');
    await tap(tester, find.text('Open'));
    await work(
      tester,
      () => find.textContaining('does not open the file').evaluate().isNotEmpty,
    );
    await tester.enterText(find.byType(TextField), 'monsoon garden');
    await tap(tester, find.text('Open'));
    await work(tester, () => sees('Restore'));
    expect(
      find.text('1 plant, 0 photos and 1 entry in the history.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Restore'));
    await work(tester, () => sees('Your plants are here again'));
    expect((await store.readGarden()).plants.single.name, 'Fern');
  });

  testWidgets('a screen reader finds each field on its own', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester);
    for (final path in ['/backup', '/plant/new']) {
      GoRouterFinder.of(tester).go(path);
      await settle(tester);
      for (final field in find.byType(EditableText).evaluate()) {
        final node = tester.getSemantics(find.byWidget(field.widget));
        expect(node.rect.height, lessThan(130), reason: '$path, $node');
      }
    }
    handle.dispose();
  });

  testWidgets('asks about reminders first, and nothing more that day', (
    tester,
  ) async {
    await add('Fern', wateredAgo: 1);
    await start(tester, isAskedAlready: false);
    expect(find.text('Shall PlantCare remind you?'), findsOneWidget);
    expect(find.text('May PlantCare look for updates?'), findsNothing);
    await tap(tester, find.text('Yes'));
    expect(scheduler.calls, contains('ask'));
    expect(scheduler.notes, isNotEmpty);
    expect(find.text('Shall PlantCare remind you?'), findsNothing);
    expect(find.text('May PlantCare look for updates?'), findsNothing);
  });

  testWidgets('the page about reminders tells what is in the way', (
    tester,
  ) async {
    await add('Fern', wateredAgo: 1);
    scheduler
      ..allowed = false
      ..maker = 'Xiaomi';
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Reminders'));
    await tap(tester, find.byType(Switch));
    expect(find.text('Your phone blocks them'), findsOneWidget);
    await tap(tester, find.text('Open the settings'));
    expect(scheduler.calls.last, 'settings false');
    scheduler.allowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    await tap(tester, find.text('Send a test'));
    expect(scheduler.calls.last, 'test Fern says hello 👋');
    await tap(tester, find.text('No'));
    expect(find.textContaining('Autostart'), findsOneWidget);
  });

  testWidgets(
    'the calendar shows what was, what is planned and what is likely',
    (tester) async {
      await add('Fern', wateredAgo: 1, rule: IntervalRule(5, 5, 5));
      await start(tester);
      await tap(tester, find.text('Calendar'));
      expect(find.text('January 2027'), findsOneWidget);
      // Yesterday, a Sunday.
      await tap(tester, find.text('3'));
      expect(find.text('Watered'), findsOneWidget);
      await tap(tester, find.text('8'));
      expect(find.text('Fern'), findsOneWidget);
      expect(find.textContaining('Likely, if'), findsNothing);
      await tap(tester, find.text('13'));
      expect(find.textContaining('Likely, if'), findsOneWidget);
      await tap(tester, find.text('14'));
      expect(find.text('Nothing is planned.'), findsOneWidget);
      // Nothing happened before this month, so there is nowhere to go back to.
      await tap(tester, find.byTooltip('Next month'));
      expect(find.text('February 2027'), findsOneWidget);
      await tap(tester, find.byTooltip('Month before'));
      expect(find.text('January 2027'), findsOneWidget);
    },
  );

  testWidgets('asks once about updates, and offers a new version', (
    tester,
  ) async {
    await add('Fern', wateredAgo: 1);
    await start(tester);
    expect(find.text('May PlantCare look for updates?'), findsOneWidget);
    await tap(tester, find.text('Yes'));
    expect(find.text('PlantCare 9.0.0 is here'), findsOneWidget);
    await tap(tester, find.text('Look'));
    expect(find.text('• Good news'), findsOneWidget);
    // There is something to lose, and no backup.
    expect(find.text('Make a backup first'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, find.text('Not now'));
    expect(find.text('PlantCare 9.0.0 is here'), findsNothing);
  });

  testWidgets('reminds of a backup once there is something to lose', (
    tester,
  ) async {
    final id = await add('Fern', wateredAgo: 1);
    await store.record([
      for (var i = 2; i < 20; i++)
        (
          plantId: id,
          care: CareKind.water,
          event: CareEvent.done(monday + -i * 3),
        ),
    ]);
    await start(tester);
    expect(find.text('Keep your plants safe'), findsOneWidget);
    await tap(tester, find.text('Later'));
    expect(find.text('Keep your plants safe'), findsNothing);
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
        '/backup',
        '/restore',
        '/updates',
        '/calendar',
        '/guide',
        '/guide/ocimum-tenuiflorum',
        '/guide/adenium-obesum',
        '/guide/mangifera-indica',
        '/reminders',
        '/names',
        '/water',
        '/plant/new?species=ocimum-tenuiflorum',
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

class FakePhoneFiles implements PhoneFiles {
  FakePhoneFiles(this.folder);

  final Directory folder;
  File? saved;
  String? name;

  @override
  Future<bool> save(
    String path, {
    required String name,
    required String type,
  }) async {
    this.name = name;
    saved = File(path).copySync('${folder.path}/saved');
    return true;
  }

  @override
  Future<String?> open() async => saved?.path;
}

class _ConfiguredAccount implements CloudAccount {
  @override
  final _TestAuth auth = _TestAuth();

  @override
  Future<void> signInWithGoogle() async => auth.currentUser = _TestUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAuth implements FirebaseAuth {
  @override
  User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestUser implements User {
  @override
  String get uid => 'garden-account';

  @override
  String get email => 'garden@example.test';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SetupCloud extends CloudController {
  var restores = 0;

  @override
  Future<bool> hasGarden(User user) async => true;

  @override
  Future<void> enable(User user) async {
    restores++;
    if (restores == 1) throw const SocketException('Offline');
  }
}
