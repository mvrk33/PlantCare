import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/backup.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import 'password_field.dart';

/// Chooses a password and makes a backup.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  String? _problem;
  var _isBusy = false;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    if (_isBusy) return;
    if (_password.text.length < Backups.leastPassword) {
      return setState(
        () => _problem =
            'Use at least ${Backups.leastPassword} letters or numbers.',
      );
    }
    if (_password.text != _again.text) {
      return setState(() => _problem = 'The two passwords are not the same.');
    }
    setState(() {
      _problem = null;
      _isBusy = true;
    });
    try {
      final isSaved = await ref
          .read(backupMemoryProvider.notifier)
          .make(_password.text);
      if (!mounted) return;
      if (isSaved) {
        say(context, 'The backup is saved');
        return context.pop();
      }
      setState(() => _isBusy = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _problem =
            'The backup could not be saved. Check that there is enough room, '
            'or choose another place.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        children: [
          const TopRow(title: 'Backup'),
          TitledCard(
            title: 'Password for the backup',
            children: [
              const Text(
                'It locks the file, with all plants, photos and history. '
                'Nobody can open it without the password, not even we. '
                'So write it down.',
              ),
              const SizedBox(height: 14),
              PasswordField(controller: _password, label: 'Password'),
              const SizedBox(height: 12),
              PasswordField(
                controller: _again,
                label: 'Once more',
                onDone: _make,
              ),
              if (_problem != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _problem!,
                    style: TextStyle(color: PlantColours.of(context).problem),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              BusyButton(
                text: 'Make the backup',
                busyText: 'Locking your plants …',
                isBusy: _isBusy,
                onPressed: _make,
              ),
              const SizedBox(height: 10),
              Text(
                'Then choose where it goes. Another place than this phone is '
                'best, such as your cloud storage or a computer.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
