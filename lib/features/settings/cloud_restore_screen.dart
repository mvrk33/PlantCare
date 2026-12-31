import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/cloud.dart';
import '../../ui/parts.dart';

/// Checks what is online before asking to merge it with the phone's garden.
class CloudRestoreScreen extends ConsumerStatefulWidget {
  const CloudRestoreScreen({required this.user, super.key});

  final User user;

  @override
  ConsumerState<CloudRestoreScreen> createState() => _CloudRestoreScreenState();
}

class _CloudRestoreScreenState extends ConsumerState<CloudRestoreScreen> {
  late Future<bool> _lookup = _findGarden();
  bool _working = false;
  String? _problem;

  CloudController get _cloud => ref.read(cloudControllerProvider.notifier);

  Future<bool> _findGarden() => _cloud.hasGarden(widget.user);

  Future<void> _restore() async {
    if (_working) return;
    setState(() {
      _working = true;
      _problem = null;
    });
    try {
      await _cloud.enable(widget.user);
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _working = false;
        _problem = switch (error) {
          CloudDeletionPending() =>
            'Account deletion has started. Return to Account to finish it.',
          GardenChangedOnline() => 'The garden changed on another phone. Try again to bring in those changes.',
          SyncInProgress() => 'A sync is in progress. Try again in a moment.',
          _ => 'The garden could not finish syncing. Check your connection and try again.',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_working,
    child: Scaffold(
      appBar: AppBar(title: const Text('Garden sync')),
      body: SafeArea(
        child: FutureBuilder<bool>(
          future: _lookup,
          builder: (context, result) {
            final found = result.data ?? false;
            final isLooking = result.connectionState != ConnectionState.done;
            final deleting = result.error is CloudDeletionPending;
            final title = isLooking
                ? 'Looking for your garden'
                : deleting
                ? 'Account deletion has started'
                : result.hasError
                ? 'Could not look for a garden'
                : found
                ? 'Your saved garden was found'
                : 'Sync this garden?';
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                TitledCard(
                  title: title,
                  children: [
                    if (widget.user.email case final email?)
                      Text(email, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    if (isLooking || _working) const LinearProgressIndicator(),
                    if (deleting)
                      const Text('Return to Account to finish deleting it.')
                    else if (!isLooking && result.hasError) ...[
                      const Text(
                        'Check your connection to look for a saved garden.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () =>
                            setState(() => _lookup = _findGarden()),
                        child: const Text('Try again'),
                      ),
                    ] else if (!isLooking) ...[
                      Text(
                        found
                            ? 'PlantCare will combine the saved garden with the plants and care history on this phone.'
                            : 'PlantCare will save your plants, care history, garden settings and small photos to this account.',
                      ),
                      const SizedBox(height: 12),
                      if (_problem case final problem?) ...[
                        Semantics(liveRegion: true, child: Text(problem)),
                        const SizedBox(height: 12),
                      ],
                      FilledButton(
                        onPressed: _working ? null : _restore,
                        child: Text(
                          _working
                              ? 'Syncing your garden…'
                              : found
                              ? 'Restore and sync'
                              : 'Turn on sync',
                        ),
                      ),
                    ],
                    TextButton(
                      onPressed: _working ? null : () => Navigator.pop(context),
                      child: const Text('Not now'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
