import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../../state/reminders.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

enum _Test { none, sent, arrived, missing }

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  late final AppLifecycleListener _lifecycle;
  var _test = _Test.none;

  @override
  void initState() {
    super.initState();
    // The user may come back from the settings of the phone.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(reminderStatusProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _pickTime(int minute) async {
    final picked = await showTimePicker(
      context: context,
      helpText: 'When should PlantCare remind you?',
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (picked == null || !mounted) return;
    await ref
        .read(reminderSettingsProvider.notifier)
        .setTime(picked.hour * 60 + picked.minute);
  }

  ReminderNote _testNote() {
    final today = ref.read(todayProvider);
    final plants = ref.read(gardenProvider).value?.plants ?? const [];
    if (plants.isEmpty ||
        (ref.read(reminderSettingsProvider).value?.isPlain ?? false)) {
      return ReminderNote(
        day: today,
        title: 'Reminders work',
        text: 'This is how PlantCare will remind you of your plants.',
      );
    }
    final plant = plants[today.number % plants.length];
    return noteFrom(
      plant,
      ref.read(photoFilesProvider),
      today,
      '${plant.name} says hello 👋',
      'If you can read this, reminders work. See you soon!',
    );
  }

  Future<void> _sendTest() async {
    final isSent = await tryTo(
      ScaffoldMessenger.of(context),
      () => ref
          .read(reminderSchedulerProvider)
          .test(_testNote(), channel: 'Daily reminder'),
    );
    if (isSent && mounted) setState(() => _test = _Test.sent);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(reminderSettingsProvider).value;
    final status = ref.watch(reminderStatusProvider).value;
    final text = Theme.of(context).textTheme;
    if (settings == null) return const Scaffold();
    final isOn = settings.isOn ?? false;
    final scheduler = ref.read(reminderSchedulerProvider);
    void open({required bool ofApp}) => tryTo(
      ScaffoldMessenger.of(context),
      () => scheduler.openSettings(ofApp: ofApp),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          children: [
            const TopRow(title: 'Reminders'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Daily reminder', style: text.titleMedium),
                    subtitle: const Text(
                      'One a day at most, and only when plants need you.',
                    ),
                    value: isOn,
                    onChanged: (value) => ref
                        .read(reminderSettingsProvider.notifier)
                        .turn(isOn: value),
                  ),
                  if (isOn) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _pickTime(settings.minuteOfDay),
                      icon: const Icon(Icons.schedule),
                      label: Text(
                        TimeOfDay(
                          hour: settings.minuteOfDay ~/ 60,
                          minute: settings.minuteOfDay % 60,
                        ).format(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'It can come up to an hour later, which saves battery.',
                      style: text.bodySmall,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Plants write it themselves'),
                      subtitle: const Text(
                        'Each day another one, in other words. Off: only how '
                        'many and which.',
                      ),
                      value: !settings.isPlain,
                      onChanged: (value) => ref
                          .read(reminderSettingsProvider.notifier)
                          .setPlain(isPlain: !value),
                    ),
                  ],
                ],
              ),
            ),
            if (isOn && status != null && !status.allowed)
              TitledCard(
                title: 'Your phone blocks them',
                children: [
                  const Text(
                    'PlantCare may not show notifications. Allow them in the '
                    'settings of the phone.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => open(ofApp: false),
                    child: const Text('Open the settings'),
                  ),
                ],
              )
            else if (isOn && status != null && status.stopped)
              TitledCard(
                title: 'Your phone stops PlantCare',
                children: [
                  const Text(
                    'Its battery use is restricted, so reminders may not come. '
                    'Under Battery, choose Unrestricted or Optimised.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => open(ofApp: true),
                    child: const Text('Open the settings'),
                  ),
                ],
              )
            else if (isOn)
              TitledCard(
                title: 'Do they arrive?',
                children: switch (_test) {
                  _Test.none => [
                    const Text(
                      'Some phones stop apps to save battery. Send a test, '
                      'close PlantCare, and wait a minute or two.',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _sendTest,
                      child: const Text('Send a test'),
                    ),
                  ],
                  _Test.sent => [
                    const Text(
                      'It is on its way. Close PlantCare now. It can take a '
                      'few minutes. Did it come?',
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() => _test = _Test.arrived),
                      child: const Text('Yes, it came'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => setState(() => _test = _Test.missing),
                      child: const Text('No'),
                    ),
                  ],
                  _Test.arrived => [
                    const Text('Good. Then the daily ones will come as well.'),
                  ],
                  _Test.missing => [
                    Text(helpFor(status?.maker ?? '')),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => open(ofApp: true),
                      child: const Text('Open the settings'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _sendTest,
                      child: const Text('Send another test'),
                    ),
                  ],
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Text(
                'Names of plants and rooms are hidden on a lock screen that '
                'hides private content.',
                style: text.bodySmall!.copyWith(
                  color: PlantColours.of(context).quietText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
