import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/species.dart';
import '../features/settings/names_screen.dart';
import '../data/backup/backups.dart';
import '../data/cloud/garden_sync.dart';
import '../data/db/app_database.dart';
import '../data/device_memory.dart';
import '../data/photo_files.dart';
import '../state/providers.dart';
import '../state/cloud.dart';
import '../state/reminders.dart';
import '../state/updates.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import '../state/species.dart';
import 'router.dart';

typedef AppData = ({
  PlantStore store,
  PhotoFiles photos,
  Backups backups,
  DeviceMemory memory,
  GardenSync? cloud,
});

/// Opens the data, and reads it once to be sure that it can be read.
Future<AppData> openData() async {
  final folder = await getApplicationSupportDirectory();
  final database = AppDatabase.file(File(p.join(folder.path, 'plants.sqlite')));
  final photos = PhotoFiles(Directory(p.join(folder.path, 'photos')));
  final data = (
    store: PlantStore(database),
    photos: photos,
    backups: Backups(
      database,
      photos,
      work: Directory(p.join((await getTemporaryDirectory()).path, 'work')),
      home: folder,
    ),
    memory: DeviceMemory(database),
    cloud: GardenSync(database, photos),
  );
  try {
    await data.store.readGarden();
  } on Object {
    await database.close();
    rethrow;
  }
  unawaited(_tidy(data));
  return data;
}

/// Not worth a word to the user when it fails. It is tried again next time.
Future<void> _tidy(AppData data) async {
  try {
    await data.backups.clearWork();
    await data.photos.tidy({
      ...await data.store.tidy(),
      ...await data.backups.neededPhotos(),
    });
  } on Object catch (error) {
    debugPrint('Tidying up failed: $error');
  }
}

/// Opens the data before anything else is shown.
class PlantCareApp extends StatefulWidget {
  const PlantCareApp({this.open = openData, super.key});

  final Future<AppData> Function() open;

  @override
  State<PlantCareApp> createState() => _PlantCareAppState();
}

class _PlantCareAppState extends State<PlantCareApp> {
  late Future<AppData> _data = _open();

  /// The page shows a failure, so it needs no other handler.
  Future<AppData> _open() => widget.open()..ignore();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (_, data) {
      if (data.connectionState != ConnectionState.done) {
        return const _Frame(home: Scaffold());
      }
      if (data.error case final error?) {
        return _Frame(
          home: Scaffold(
            body: ProblemPage(
              error: error,
              onRetry: () => setState(() {
                _data = _open();
              }),
            ),
          ),
        );
      }
      final (:store, :photos, :backups, :memory, :cloud) = data.requireData;
      return ProviderScope(
        retry: (_, _) => null,
        overrides: [
          storeProvider.overrideWithValue(store),
          photoFilesProvider.overrideWithValue(photos),
          backupsProvider.overrideWithValue(backups),
          deviceMemoryProvider.overrideWithValue(memory),
          gardenSyncProvider.overrideWithValue(cloud),
        ],
        child: const PlantCarePages(),
      );
    },
  );
}

/// The clock and the signs beside it, dark on light pages. A picture that goes
/// up to the top sets its own.
Widget _withStatusBar(BuildContext context, Widget? child) =>
    AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: child!,
    );

class _Frame extends StatelessWidget {
  const _Frame({required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PlantCare',
    debugShowCheckedModeBanner: false,
    theme: plantTheme(Brightness.light),
    darkTheme: plantTheme(Brightness.dark),
    builder: _withStatusBar,
    home: home,
  );
}

/// The app itself, once its data is open.
class PlantCarePages extends ConsumerStatefulWidget {
  const PlantCarePages({super.key});

  @override
  ConsumerState<PlantCarePages> createState() => _PlantCarePagesState();
}

class _PlantCarePagesState extends ConsumerState<PlantCarePages> {
  final _router = createRouter();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(todayProvider.notifier).refresh();
        ref.read(updatesProvider.notifier).lookIfDue();
        unawaited(ref.read(cloudControllerProvider.notifier).sync());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(reminderKeeperProvider);
    ref.watch(keepGardenSyncedProvider);
    return MaterialApp.router(
      title: 'PlantCare',
      debugShowCheckedModeBanner: false,
      theme: plantTheme(Brightness.light),
      darkTheme: plantTheme(Brightness.dark),
      builder: (context, child) => _withStatusBar(
        context,
        // Before all else, once.
        switch (ref.watch(plantNamesProvider)) {
          AsyncData(value: PlantNames(isAsked: false)) => const NamesScreen(
            isFirst: true,
          ),
          AsyncLoading() => const Scaffold(),
          _ => child,
        },
      ),
      routerConfig: _router,
    );
  }
}
