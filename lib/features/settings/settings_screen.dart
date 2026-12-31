import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/about.dart';
import '../../domain/calendar_day.dart';
import '../../domain/care_planner.dart';
import '../../domain/species.dart';
import '../../state/backup.dart';
import '../../state/providers.dart';
import '../../state/reminders.dart';
import '../../state/species.dart';
import '../../state/updates.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(preferencesProvider).value;
    if (now == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    void save({Closeness? closeness, Set<int>? blocked, bool? isGrouped}) {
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

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: roomBelow(context)),
          children: [
            const PageTitle('Settings'),
            TitledCard(
              title: 'Days with time for plants',
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 0,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Pill(
                        text: shortWeekday(day),
                        tooltip: weekdayName(day),
                        isChosen: !now.blockedWeekdays.contains(day),
                        onTap: () => save(
                          blocked: now.blockedWeekdays.contains(day)
                              ? ({...now.blockedWeekdays}..remove(day))
                              : {...now.blockedWeekdays, day},
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Plants that cannot wait still come up on other days, and '
                  'Today says which ones.',
                  style: text.bodySmall,
                ),
              ],
            ),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Group plants into rounds',
                      style: text.titleMedium,
                    ),
                    subtitle: const Text(
                      'Never outside the days that are fine for a plant.',
                    ),
                    value: now.isGrouped,
                    onChanged: (value) => save(isGrouped: value),
                  ),
                  if (now.isGrouped) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 0,
                      children: [
                        for (final closeness in Closeness.values)
                          Pill(
                            text: closeness.title,
                            isChosen: closeness == now.closeness,
                            onTap: () => save(closeness: closeness),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(now.closeness.about, style: text.bodySmall),
                  ],
                ],
              ),
            ),
            const _RemindersCard(),
            const _NamesCard(),
            const _YourData(),
            const _UpdatesCard(),
            SoftCard(
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'PlantCare',
                useRootNavigator: true,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Licences', style: text.titleSmall),
                        Text(
                          'The free work of others inside PlantCare',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.quietText),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemindersCard extends ConsumerWidget {
  const _RemindersCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(reminderSettingsProvider).value;
    final text = Theme.of(context).textTheme;
    final minute = settings?.minuteOfDay ?? 0;
    return SoftCard(
      onTap: () => context.push('/reminders'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reminders', style: text.titleSmall),
                Text(
                  settings?.isOn ?? false
                      ? 'Every day at ${TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context)}, when plants need you'
                      : 'Off',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: PlantColours.of(context).quietText),
        ],
      ),
    );
  }
}

/// The language of the names of plants.
class _NamesCard extends ConsumerWidget {
  const _NamesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final names = ref.watch(plantNamesProvider).value;
    return SoftCard(
      onTap: () => context.push('/names'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Plant names', style: text.titleSmall),
                Text(switch (names) {
                  PlantNames(language: final language?, isInScript: true) =>
                    '${language.title}, in its own letters',
                  PlantNames(language: final language?) =>
                    '${language.title}, in English letters',
                  _ => 'English only',
                }, style: text.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: PlantColours.of(context).quietText),
        ],
      ),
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
    final text = Theme.of(context).textTheme;

    Future<void> export() async {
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
      final backups = ref.read(backupsProvider);
      final messenger = ScaffoldMessenger.of(context);
      final isDone = await tryTo(messenger, backups.bringBack);
      if (!isDone || !context.mounted) return;
      ref.invalidate(replacedAtProvider);
      say(context, 'The earlier plants are here again');
    }

    Future<void> erase() async {
      final isSure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete everything?'),
          content: const Text(
            'All plants, photos and history on this phone go. This cannot be '
            'undone. Backups that you have saved elsewhere stay.',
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
      final isDone = await tryTo(messenger, backups.eraseEverything);
      if (!isDone || !context.mounted) return;
      ref.invalidate(replacedAtProvider);
      say(context, 'Everything is deleted');
    }

    return TitledCard(
      title: 'Your data',
      children: [
        Text(
          'Everything stays on this phone. '
          '${madeAt == null ? 'There is no backup yet.' : 'Last backup: ${dayInside(CalendarDay.of(madeAt), today)}.'}',
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => context.push('/backup'),
          child: const Text('Make a backup'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => context.push('/restore'),
          child: const Text('Restore a backup'),
        ),
        if (replacedAt != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: bringBack,
            child: Text(
              'Back to the plants from before '
              '${dayInside(CalendarDay.of(replacedAt), today)}',
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(onPressed: export, child: const Text('Export')),
            TextButton(
              onPressed: erase,
              style: TextButton.styleFrom(
                foregroundColor: PlantColours.of(context).problem,
              ),
              child: const Text('Delete everything'),
            ),
          ],
        ),
        Text(
          'An export has tables and photos that any computer can read. It is '
          'not locked, and PlantCare cannot read it back.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class _UpdatesCard extends ConsumerWidget {
  const _UpdatesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(updatesProvider);
    final text = Theme.of(context).textTheme;
    final version = updates.release?.version;
    return SoftCard(
      onTap: updates.isAvailable ? () => context.push('/updates') : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  updates.isAvailable ? 'Updates' : 'Version',
                  style: text.titleSmall,
                ),
                Text(
                  version == null
                      ? 'PlantCare $appVersion'
                      : 'PlantCare $version is here. You have $appVersion.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          if (updates.isAvailable)
            Icon(
              Icons.chevron_right,
              color: PlantColours.of(context).quietText,
            ),
        ],
      ),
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
