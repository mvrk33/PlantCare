import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/about.dart';
import '../../domain/calendar_day.dart';
import '../../domain/updates.dart';
import '../../state/backup.dart';
import '../../state/providers.dart';
import '../../state/updates.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/problem_words.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

class UpdatesScreen extends ConsumerWidget {
  const UpdatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(updatesProvider);
    final updates = ref.read(updatesProvider.notifier);
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    final now = ref.watch(clockProvider)();
    final today = ref.watch(todayProvider);
    final hasPlants =
        ref.watch(gardenProvider).value?.plants.isNotEmpty ?? false;
    final backup = ref.watch(backupMemoryProvider).value;
    final release = view.release;
    final isIdle = view.phase == UpdatePhase.idle;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          children: [
            const TopRow(title: 'Updates'),
            if (release != null) ...[
              if (hasPlants && (backup?.isOlderThan(7, now) ?? false))
                TitledCard(
                  title: 'Make a backup first',
                  children: [
                    const Text(
                      'An update keeps your plants. A backup is there in case '
                      'something goes wrong anyway.',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: isIdle ? () => context.push('/backup') : null,
                      child: const Text('Backup'),
                    ),
                  ],
                ),
              TitledCard(
                title: 'PlantCare ${release.version}',
                children: [
                  Text(
                    'You have $appVersion. The download has '
                    '${(release.file.size / 1000000).ceil()} MB.',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  if (isIdle)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'PlantCare updates come from GitHub. Android may ask you to allow installs from this source. You still approve each update.',
                      ),
                    ),
                  switch (view.phase) {
                    UpdatePhase.downloading => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: view.part == 0 ? null : view.part,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          semanticsLabel: 'Downloading',
                        ),
                        TextButton(
                          onPressed: updates.stop,
                          child: const Text('Stop'),
                        ),
                      ],
                    ),
                    UpdatePhase.installing => const Text(
                      'Android asks you now whether to install it.',
                    ),
                    _ => FilledButton(
                      onPressed: isIdle ? updates.install : null,
                      child: const Text('Update'),
                    ),
                  },
                  if (release.notes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('What is new', style: text.titleSmall),
                    const SizedBox(height: 4),
                    Text(plainNotes(release.notes)),
                  ],
                ],
              ),
            ] else
              SoftCard(
                child: Row(
                  children: [
                    const Picture('seedling', size: 48),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PlantCare $appVersion'),
                          Text(
                            view.memory.lookedAt == null
                                ? 'Not looked for updates yet'
                                : 'The newest version, as of '
                                      '${dayInside(CalendarDay.of(view.memory.lookedAt!), today)}',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (view.problem case final problem?)
              SoftCard(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    updateProblemWords(problem),
                    style: TextStyle(color: c.problem),
                  ),
                ),
              ),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Look once a day', style: text.titleMedium),
                    subtitle: const Text(
                      'Asks GitHub for the list of versions. Nothing about you '
                      'or your plants is sent.',
                    ),
                    value: view.memory.isAllowed ?? false,
                    onChanged: updates.allow,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: isIdle ? updates.look : null,
                    child: Text(
                      view.phase == UpdatePhase.looking
                          ? 'Looking …'
                          : 'Look now',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
