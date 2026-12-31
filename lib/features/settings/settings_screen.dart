import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/about.dart';
import '../../domain/calendar_day.dart';
import '../../domain/care_planner.dart';
import '../../domain/species.dart';
import '../../state/backup.dart';
import '../../state/cloud.dart';
import '../../state/providers.dart';
import '../../state/reminders.dart';
import '../../state/species.dart';
import '../../state/updates.dart';
import '../../state/water.dart';
import '../../ui/parts.dart';
import '../../ui/words.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(preferencesProvider).value;
    if (now == null) return const Scaffold();
    final reminders = ref.watch(reminderSettingsProvider).value;
    final minute = reminders?.minuteOfDay ?? 0;
    final names = ref.watch(plantNamesProvider).value;
    final water = ref.watch(homeWaterProvider).value;
    final updates = ref.watch(updatesProvider);
    final version = updates.release?.version;
    final account = ref.watch(cloudAccountProvider);
    void open(Widget sheet) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: roomBelow(context)),
          children: [
            const PageTitle('Settings'),
            ActionGroup(
              title: 'Care',
              rows: [
                ActionRow(
                  icon: Icons.notifications_outlined,
                  title: 'Reminders',
                  about: reminders?.isOn ?? false
                      ? 'Every day at ${TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context)}, when plants need you'
                      : 'Off',
                  onTap: () => context.push('/reminders'),
                ),
                ActionRow(
                  icon: Icons.water_drop_outlined,
                  title: 'Your water',
                  about: water == null
                      ? 'Bore, tap or RO: tells which plants like it'
                      : waterWords(water),
                  onTap: () => context.push('/water'),
                ),
                ActionRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Your plant days',
                  about: now.blockedWeekdays.isEmpty
                      ? 'Any day'
                      : now.blockedWeekdays.length == 7
                      ? 'None'
                      : [
                          for (var day = 1; day <= 7; day++)
                            if (!now.blockedWeekdays.contains(day))
                              shortWeekday(day),
                        ].join(', '),
                  onTap: () => open(const _DaysSheet()),
                ),
                ActionRow(
                  icon: Icons.workspaces_outline,
                  title: 'Water plants together',
                  about: now.isGrouped ? now.closeness.title : 'Off',
                  onTap: () => open(const _RoundsSheet()),
                ),
              ],
            ),
            ActionGroup(
              title: 'Look',
              rows: [
                ActionRow(
                  icon: Icons.translate,
                  title: 'Plant names',
                  about: switch (names) {
                    PlantNames(language: final language?, isInScript: true) =>
                      '${language.title}, in its own letters',
                    PlantNames(language: final language?) =>
                      '${language.title}, in English letters',
                    _ => 'English only',
                  },
                  onTap: () => context.push('/names'),
                ),
              ],
            ),
            const _YourData(),
            if (account.value != null || account.hasError)
              ActionGroup(
                title: 'Sync',
                rows: [
                  ActionRow(
                    icon: Icons.cloud_outlined,
                    title: 'Account',
                    about:
                        ref.watch(cloudUserProvider).value?.email ??
                        'Keep your garden on several phones',
                    onTap: () => context.push('/account'),
                  ),
                ],
              ),
            ActionGroup(
              title: 'About',
              rows: [
                ActionRow(
                  icon: Icons.system_update_outlined,
                  title: updates.isAvailable ? 'Updates' : 'Version',
                  about: version == null
                      ? 'PlantCare $appVersion'
                      : 'PlantCare $version is here. You have $appVersion.',
                  onTap: updates.isAvailable
                      ? () => context.push('/updates')
                      : null,
                ),
                ActionRow(
                  icon: Icons.favorite_border,
                  title: 'Licences',
                  about: 'The free work of others inside PlantCare',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'PlantCare',
                    useRootNavigator: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps [change] of the preferences.
void _save(
  BuildContext context,
  WidgetRef ref, {
  Closeness? closeness,
  Set<int>? blocked,
  bool? isGrouped,
}) {
  final now = ref.read(preferencesProvider).value;
  if (now == null) return;
  final store = ref.read(storeProvider);
  tryTo(
    ScaffoldMessenger.of(context),
    () => store.savePreferences(
      PlanPreferences(
        closeness: closeness ?? now.closeness,
        blockedWeekdays: blocked ?? now.blockedWeekdays,
        isGrouped: isGrouped ?? now.isGrouped,
      ),
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
}

class _DaysSheet extends ConsumerWidget {
  const _DaysSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked =
        ref.watch(preferencesProvider).value?.blockedWeekdays ?? const <int>{};
    return _Sheet(
      title: 'Your plant days',
      children: [
        Text(
          'On which days do you have time? Plants that cannot wait still come '
          'up on other days, and Today says which ones.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (var day = 1; day <= 7; day++)
              Pill(
                text: shortWeekday(day),
                tooltip: weekdayName(day),
                isChosen: !blocked.contains(day),
                onTap: () => _save(
                  context,
                  ref,
                  blocked: blocked.contains(day)
                      ? ({...blocked}..remove(day))
                      : {...blocked, day},
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RoundsSheet extends ConsumerWidget {
  const _RoundsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(preferencesProvider).value;
    if (now == null) return const SizedBox();
    return _Sheet(
      title: 'Water plants together',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Group plants into rounds'),
          subtitle: const Text(
            'Fewer trips with the can. Never outside the days that are fine '
            'for a plant.',
          ),
          value: now.isGrouped,
          onChanged: (value) => _save(context, ref, isGrouped: value),
        ),
        if (now.isGrouped) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final closeness in Closeness.values)
                Pill(
                  text: closeness.title,
                  isChosen: closeness == now.closeness,
                  onTap: () => _save(context, ref, closeness: closeness),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            now.closeness.about,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// Backup, restore, export and erase.
class _YourData extends ConsumerWidget {
  const _YourData();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final madeAt = ref.watch(backupMemoryProvider).value?.madeAt;
    final replacedAt = ref.watch(replacedAtProvider).value;
    final isSynced = ref.watch(cloudEnabledProvider).value ?? false;

    Future<void> export() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export without a password?'),
          content: const Text(
            'Anyone with this file can read your notes and see your photos. '
            'PlantCare cannot restore an export. For a private copy you can restore, choose Make a backup instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Export anyway'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      var isSaved = false;
      final isDone = await tryTo(messenger, () async {
        isSaved = await ref.read(backupMemoryProvider.notifier).export();
      });
      if (isDone && isSaved && context.mounted) {
        say(context, 'The export is saved');
      }
    }

    Future<void> bringBack() async {
      if (isSynced) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Bring back the earlier garden?'),
            content: const Text(
              'Sync will turn off on this phone. Your garden saved online stays available in Account.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Bring it back'),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
      }
      final backups = ref.read(backupsProvider);
      final messenger = ScaffoldMessenger.of(context);
      final cloud = ref.read(cloudControllerProvider.notifier);
      final isDone = await tryTo(
        messenger,
        () => cloud.replaceLocal(backups.bringBack),
      );
      if (!isDone || !context.mounted) return;
      ref.invalidate(replacedAtProvider);
      say(context, 'The earlier plants are here again');
    }

    Future<void> erase() async {
      final isSure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete everything?'),
          content: Text(
            'All plants, photos and history on this phone go. This cannot be '
            'undone. Backups that you have saved elsewhere stay.'
            '${isSynced ? ' Sync turns off on this phone, and your saved garden stays online.' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete everything'),
            ),
          ],
        ),
      );
      if (isSure != true || !context.mounted) return;
      final backups = ref.read(backupsProvider);
      final messenger = ScaffoldMessenger.of(context);
      final cloud = ref.read(cloudControllerProvider.notifier);
      final isDone = await tryTo(
        messenger,
        () => cloud.replaceLocal(backups.eraseEverything),
      );
      if (!isDone || !context.mounted) return;
      ref.invalidate(replacedAtProvider);
      say(context, 'Everything is deleted');
    }

    return ActionGroup(
      title: 'Your data, only on this phone',
      rows: [
        ActionRow(
          icon: Icons.shield_outlined,
          title: 'Make a backup',
          about: madeAt == null
              ? 'There is no backup yet'
              : 'Last backup: ${dayInside(CalendarDay.of(madeAt), today)}',
          onTap: () => context.push('/backup'),
        ),
        ActionRow(
          icon: Icons.settings_backup_restore,
          title: 'Restore a backup',
          onTap: () => context.push('/restore'),
        ),
        if (replacedAt != null)
          ActionRow(
            icon: Icons.undo,
            title:
                'Back to the plants from before '
                '${dayInside(CalendarDay.of(replacedAt), today)}',
            isOpening: false,
            onTap: bringBack,
          ),
        ActionRow(
          icon: Icons.ios_share,
          title: 'Export',
          about:
              'Tables and photos for any computer. Not locked, and PlantCare '
              'cannot read it back',
          isOpening: false,
          onTap: export,
        ),
        ActionRow(
          icon: Icons.delete_outline,
          title: 'Delete everything',
          isDanger: true,
          isOpening: false,
          onTap: erase,
        ),
      ],
    );
  }
}

extension on Closeness {
  String get title => switch (this) {
    Closeness.fewerDays => 'Fewer care days',
    Closeness.balanced => 'Balanced',
    Closeness.idealDays => 'Ideal days',
  };

  String get about => switch (this) {
    Closeness.fewerDays =>
      'Plants wait a little longer and get slightly less water.',
    Closeness.balanced => 'A few days a week, and close to what plants like.',
    Closeness.idealDays => 'Each plant on its best day, on more days.',
  };
}
