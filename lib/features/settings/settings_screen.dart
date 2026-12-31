import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/care_planner.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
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
                  runSpacing: 8,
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
                      runSpacing: 8,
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
            SoftCard(
              child: Row(
                children: [
                  const Picture('sparkles', size: 40),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Everything stays on this phone. There is no backup '
                      'yet, so uninstalling the app deletes your plants.',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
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
