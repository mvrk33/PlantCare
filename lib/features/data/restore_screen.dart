import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../state/backup.dart';
import '../../state/cloud.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';
import 'password_field.dart';

/// Chooses a backup, opens it, shows what is inside, and then restores it.
class RestoreScreen extends ConsumerStatefulWidget {
  const RestoreScreen({this.isSetup = false, this.initialPath, super.key});

  final bool isSetup;
  final String? initialPath;

  @override
  ConsumerState<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends ConsumerState<RestoreScreen> {
  final _password = TextEditingController();
  late String? _path = widget.initialPath;
  OpenedBackup? _opened;
  String? _problem;
  var _isBusy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_isBusy) return;
    setState(() {
      _problem = null;
      _isBusy = true;
    });
    String? problem;
    try {
      await work();
    } on CannotOpenException {
      problem =
          'This password does not open the file, or the file is damaged. '
          'Nothing on this phone was changed.';
    } on NewerBackupException {
      problem = 'This backup is from a newer PlantCare. Update the app first.';
    } on NotABackupException {
      problem =
          'This is no complete backup of PlantCare. Nothing on this phone was '
          'changed.';
    } on SyncInProgress {
      problem = 'A sync is in progress. Wait a moment and try restoring again.';
    } on Object {
      problem =
          'That did not work. Check that there is enough room on this phone. '
          'Your plants are as they were.';
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _problem = problem;
    });
  }

  Future<void> _choose() => _run(() async {
    final path = await ref.read(phoneFilesProvider).open();
    if (path != null && mounted) {
      setState(() {
        _path = path;
        _opened = null;
      });
    }
  });

  Future<void> _open() => _run(() async {
    final opened = await ref.read(backupsProvider).open(_path!, _password.text);
    if (mounted) setState(() => _opened = opened);
  });

  Future<void> _restore() => _run(() async {
    final backups = ref.read(backupsProvider);
    await ref
        .read(cloudControllerProvider.notifier)
        .replaceLocal(() => backups.restore(_opened!));
    if (!mounted) return;
    ref.invalidate(replacedAtProvider);
    say(context, 'Your plants are here again');
    if (widget.isSetup) {
      context.pop(true);
    } else {
      context.go('/today');
    }
  });

  @override
  Widget build(BuildContext context) {
    final opened = _opened;
    final here = ref.watch(gardenProvider).value?.plants.length ?? 0;
    final today = ref.watch(todayProvider);
    final isSynced = ref.watch(cloudEnabledProvider).value ?? false;
    return PopScope(
      canPop: !_isBusy,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            children: [
              const TopRow(title: 'Restore a backup'),
              if (_path == null)
                TitledCard(
                  title: 'Your backup',
                  children: [
                    const Text(
                      'Choose the file that ends in .plantcare, from this phone '
                      'or your cloud storage.',
                    ),
                    const SizedBox(height: 14),
                    BusyButton(
                      text: 'Choose the file',
                      busyText: 'Fetching the file …',
                      isBusy: _isBusy,
                      onPressed: _choose,
                    ),
                  ],
                )
              else if (opened == null)
                TitledCard(
                  title: 'Its password',
                  children: [
                    const Text('Open the backup to preview what it contains.'),
                    const SizedBox(height: 8),
                    PasswordField(
                      controller: _password,
                      label: 'Password of the backup',
                      onDone: _open,
                    ),
                    const SizedBox(height: 14),
                    BusyButton(
                      text: 'Open',
                      busyText: 'Opening and checking …',
                      isBusy: _isBusy,
                      onPressed: _open,
                    ),
                    TextButton(
                      onPressed: _isBusy ? null : _choose,
                      child: const Text('Other file'),
                    ),
                  ],
                )
              else
                TitledCard(
                  title:
                      'Backup from '
                      '${dayInside(CalendarDay.of(opened.madeAt), today)}',
                  children: [
                    Text(
                      '${count(opened.plants, 'plant', 'plants')}, '
                      '${count(opened.photos, 'photo', 'photos')} and '
                      '${count(opened.entries, 'entry', 'entries')} in the '
                      'history.',
                    ),
                    if (here > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'It replaces the ${count(here, 'plant', 'plants')} on '
                        'this phone. You can bring those back for 30 days, in '
                        'the settings.',
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Restoring replaces the garden data on this phone.',
                      ),
                    ],
                    if (isSynced) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Sync will turn off on this phone. Your garden saved online stays available in Account.',
                      ),
                    ],
                    const SizedBox(height: 14),
                    BusyButton(
                      text: 'Restore',
                      busyText: 'Bringing your plants back …',
                      isBusy: _isBusy,
                      onPressed: _restore,
                    ),
                  ],
                ),
              if (_problem != null)
                SoftCard(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _problem!,
                      style: TextStyle(color: PlantColours.of(context).problem),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
