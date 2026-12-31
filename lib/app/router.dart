import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/species.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/data/backup_screen.dart';
import '../features/data/restore_screen.dart';
import '../features/guide/guide_screen.dart';
import '../features/guide/species_screen.dart';
import '../features/plants/plant_form.dart';
import '../features/plants/plant_screen.dart';
import '../features/plants/plants_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/settings/names_screen.dart';
import '../features/settings/account_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/water_screen.dart';
import '../features/spaces/spaces_screen.dart';
import '../features/today/today_screen.dart';
import '../features/updates/updates_screen.dart';
import '../state/species.dart';
import '../ui/bar.dart';

GoRouter createRouter() => GoRouter(
  initialLocation: '/today',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, _, shell) => Consumer(
        builder: (context, ref, garden) =>
            switch (ref.watch(plantNamesProvider)) {
              AsyncData(value: PlantNames(isAsked: false)) =>
                const AccountScreen.welcome(),
              AsyncLoading() => const Scaffold(),
              _ => garden!,
            },
        child: Scaffold(
          // Pages go on behind the bar.
          extendBody: true,
          body: shell,
          bottomNavigationBar: PlantBar(
            items: const [
              (icon: Icons.water_drop_outlined, label: 'Today'),
              (icon: Icons.local_florist_outlined, label: 'Plants'),
              (icon: Icons.home_outlined, label: 'Spaces'),
              (icon: Icons.settings_outlined, label: 'Settings'),
            ],
            chosen: shell.currentIndex,
            onChosen: (index) => shell.goBranch(
              index,
              initialLocation: index == shell.currentIndex,
            ),
            onPlus: () => context.push('/plant/new'),
          ),
        ),
      ),
      branches: [
        for (final (path, page) in const [
          ('/today', TodayScreen()),
          ('/plants', PlantsScreen()),
          ('/spaces', SpacesScreen()),
          ('/settings', SettingsScreen()),
        ])
          StatefulShellBranch(
            routes: [GoRoute(path: path, builder: (_, _) => page)],
          ),
      ],
    ),
    GoRoute(
      path: '/plant/new',
      builder: (_, state) =>
          PlantForm(speciesId: state.uri.queryParameters['species']),
    ),
    GoRoute(path: '/water', builder: (_, _) => const WaterScreen()),
    GoRoute(path: '/names', builder: (_, _) => const NamesScreen()),
    GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
    GoRoute(path: '/guide', builder: (_, _) => const GuideScreen()),
    GoRoute(
      path: '/guide/:id',
      builder: (_, state) => SpeciesScreen(state.pathParameters['id']!),
    ),
    GoRoute(path: '/backup', builder: (_, _) => const BackupScreen()),
    GoRoute(
      path: '/restore',
      builder: (_, state) => RestoreScreen(
        isSetup: state.uri.queryParameters['setup'] == '1',
        initialPath: state.extra as String?,
      ),
    ),
    GoRoute(path: '/calendar', builder: (_, _) => const CalendarScreen()),
    GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
    GoRoute(path: '/updates', builder: (_, _) => const UpdatesScreen()),
    GoRoute(
      path: '/plant/:id',
      builder: (_, state) => PlantScreen(state.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'edit',
          builder: (_, state) => PlantForm(id: state.pathParameters['id']),
        ),
      ],
    ),
  ],
);
