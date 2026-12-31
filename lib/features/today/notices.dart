import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/backup.dart';
import '../../state/providers.dart';
import '../../state/reminders.dart';
import '../../state/updates.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';

/// At most one thing about the app itself, below the plants.
class Notices extends ConsumerWidget {
  const Notices(this.view, {super.key});

  final TodayView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final updates = ref.watch(updatesProvider);
    final backup = ref.watch(backupMemoryProvider).value;
    final entries = view.garden.plants.fold(
      0,
      (sum, plant) => sum + plant.history.length,
    );
    final reminders = ref.watch(reminderSettingsProvider).value;
    if (reminders != null && reminders.isOn == null) {
      final settings = ref.read(reminderSettingsProvider.notifier);
      return _Notice(
        picture: 'droplet',
        title: 'Shall PlantCare remind you?',
        text:
            'Once a day at most, at 8 in the morning, and only when plants '
            'need you. You can change the time in the settings.',
        yes: 'Yes',
        onYes: () => settings.turn(isOn: true),
        no: 'No',
        onNo: () => settings.turn(isOn: false),
      );
    }
    if (backup != null && backup.shouldRemind(now, entries: entries)) {
      return _Notice(
        picture: 'sparkles',
        title: 'Keep your plants safe',
        text: backup.madeAt == null
            ? 'There is no backup yet. If this phone is lost, so are they.'
            : 'The last backup is more than a month old.',
        yes: 'Backup',
        onYes: () => context.push('/backup'),
        no: 'Later',
        onNo: ref.read(backupMemoryProvider.notifier).later,
      );
    }
    if (updates.shouldOffer(now)) {
      return _Notice(
        picture: 'bouquet',
        title: 'PlantCare ${updates.release!.version} is here',
        text: 'See what is new, and update.',
        yes: 'Look',
        onYes: () => context.push('/updates'),
        no: 'Not now',
        onNo: ref.read(updatesProvider.notifier).notNow,
      );
    }
    // One question a day is enough.
    if (updates.shouldAsk && reminders?.answeredOn != view.today) {
      return _Notice(
        picture: 'bouquet',
        title: 'May PlantCare look for updates?',
        text:
            'Once a day it would ask GitHub for the newest version. Nothing '
            'about you or your plants is sent.',
        yes: 'Yes',
        onYes: () => ref.read(updatesProvider.notifier).allow(true),
        no: 'No',
        onNo: () => ref.read(updatesProvider.notifier).allow(false),
      );
    }
    return const SizedBox();
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.picture,
    required this.title,
    required this.text,
    required this.yes,
    required this.onYes,
    required this.no,
    required this.onNo,
  });

  final String picture;
  final String title;
  final String text;
  final String yes;
  final VoidCallback onYes;
  final String no;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Picture(picture, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  Text(text, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          children: [
            TextButton(onPressed: onNo, child: Text(no)),
            FilledButton(onPressed: onYes, child: Text(yes)),
          ],
        ),
      ],
    ),
  );
}
