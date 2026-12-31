import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/cloud.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../ui/parts.dart';
import 'cloud_restore_screen.dart';
import 'google_sign_in_button.dart';
import 'welcome_screen.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key}) : isWelcome = false;

  const AccountScreen.welcome({super.key}) : isWelcome = true;

  final bool isWelcome;

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

enum _EmailAction { signIn, create, reset, confirm }

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _working = false;
  String? _message;

  CloudController get _controller => ref.read(cloudControllerProvider.notifier);

  Future<void> _run(Future<void> Function() action) async {
    if (_working) return;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      await action();
    } on Exception catch (error) {
      if (mounted) setState(() => _message = _errorText(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  static String _errorText(Object error) => switch (error) {
    CloudDeletionPending() =>
      'Account deletion has started. Choose Delete account to finish.',
    GardenChangedOnline() => 'The garden changed on another phone. Sync again to pick up those changes.',
    FirebaseAuthException(
      code: 'invalid-credential' || 'wrong-password' || 'user-not-found',
    ) =>
      'Check the email and password and try again.',
    FirebaseAuthException(code: 'email-already-in-use') =>
      'This email already has an account. Sign in to use it.',
    FirebaseAuthException(code: 'weak-password') =>
      'Choose a stronger password.',
    FirebaseAuthException(code: 'too-many-requests') =>
      'There have been too many attempts. Try again later.',
    FirebaseAuthException(code: 'operation-not-allowed') =>
      'This sign-in method is unavailable.',
    _ => 'Could not finish. Check your connection and try again.',
  };

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(cloudAccountProvider);
    final session = ref.watch(cloudUserProvider);
    final enabled = ref.watch(cloudEnabledProvider).value ?? false;
    final status = ref.watch(cloudControllerProvider);
    final busy = _working || status.busy;
    final user = session.value;
    final message =
        _message ?? (status.error == null ? null : _errorText(status.error!));

    if (widget.isWelcome) {
      final service = account.value;
      return WelcomeScreen(
        isCloudAvailable: service != null || account.isLoading,
        isSignedIn: user != null,
        isBusy: busy,
        showRestore: user != null && !enabled,
        message: message,
        onGoogle: busy || service == null ? null : () => _google(service),
        onEmail: busy || service == null
            ? null
            : () => _email(service, _EmailAction.signIn),
        onRestore: busy || user == null
            ? null
            : () => _run(() => _chooseSync(user)),
        onRetry: account.hasError || session.hasError
            ? () => ref.invalidate(cloudAccountProvider)
            : null,
        onStart: _working ? null : () => _run(_finishWelcome),
        onBackup: busy ? null : () => _run(_fromFile),
      );
    }

    final lastSync = ref.watch(cloudLastSyncProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(top: 12, bottom: 32),
          children: [
            if (busy || account.isLoading || session.isLoading)
              const LinearProgressIndicator(),
            if (account.hasError || session.hasError)
              FilledButton.tonal(
                onPressed: () => ref.invalidate(cloudAccountProvider),
                child: const Text('Try again'),
              )
            else if (account.hasValue && account.value == null)
              const SoftCard(
                child: Text(
                  'Cloud sync is unavailable in this build. You can restore a backup file instead.',
                ),
              )
            else if ((session.hasValue, account.value) case (
              true,
              final service?,
            )) ...[
              if (user == null)
                TitledCard(
                  title: 'Keep your garden on several phones',
                  children: [
                    const Text(
                      'Sign in to save your garden online and open it on another phone.',
                    ),
                    const SizedBox(height: 16),
                    GoogleSignInButton(
                      onPressed: busy ? null : () => _google(service),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => _email(service, _EmailAction.signIn),
                      child: const Text(
                        'Continue with email',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => _email(service, _EmailAction.create),
                      child: const Text('Create an account with email'),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => _email(service, _EmailAction.reset),
                      child: const Text('Reset password'),
                    ),
                  ],
                )
              else ...[
                TitledCard(
                  title: 'Signed in',
                  children: [
                    Text(user.email ?? user.displayName ?? 'PlantCare account'),
                  ],
                ),
                TitledCard(
                  title: 'Garden sync',
                  children: [
                    Text(
                      enabled
                          ? 'PlantCare syncs your plants, care history, settings and small photos while the app is open.'
                          : 'Choose whether to keep this garden in your account.',
                    ),
                    if ((enabled, lastSync) case (true, final time?))
                      Text(
                        'Last synced ${MaterialLocalizations.of(context).formatShortDate(time)} at ${TimeOfDay.fromDateTime(time).format(context)}',
                      ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: busy
                          ? null
                          : enabled
                          ? () => _run(() => _controller.sync(showError: true))
                          : () => _run(() => _chooseSync(user)),
                      child: Text(enabled ? 'Sync now' : 'Set up sync'),
                    ),
                  ],
                ),
                ActionGroup(
                  title: 'Account options',
                  rows: [
                    ActionRow(
                      icon: Icons.logout,
                      title: 'Sign out',
                      about: 'Keep the garden on this phone',
                      onTap: busy ? null : () => _signOut(user),
                    ),
                    ActionRow(
                      icon: Icons.delete_outline,
                      title: 'Delete account',
                      about: 'Permanently remove the garden saved online',
                      isDanger: true,
                      onTap: busy ? null : () => _delete(user),
                    ),
                  ],
                ),
              ],
            ],
            if (message != null) ...[
              const SizedBox(height: 12),
              SoftCard(
                child: Semantics(liveRegion: true, child: Text(message)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _google(CloudAccount service) => _run(() async {
    await service.signInWithGoogle();
    if (service.auth.currentUser case final user? when mounted) {
      await _chooseSync(user);
    }
  });

  Future<void> _finishWelcome() {
    // Use the device's suggested language. The full chooser is in Settings.
    final names = ref.read(plantNamesProvider).value;
    return ref
        .read(plantNamesProvider.notifier)
        .choose(names?.language, isInScript: names?.isInScript ?? false);
  }

  Future<void> _fromFile() async {
    final path = await ref.read(phoneFilesProvider).open();
    if (path == null || !mounted) return;
    final restored = await context.push<bool>('/restore?setup=1', extra: path);
    if (restored == true && mounted) await _finishWelcome();
  }

  Future<void> _chooseSync(User user) async {
    final restored = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CloudRestoreScreen(user: user)),
    );
    if (restored == true && widget.isWelcome && mounted) {
      await _finishWelcome();
    }
  }

  Future<void> _signOut(User user) => _run(() async {
    final confirmed = await _confirm(
      'Sign out?',
      'The garden stays on this phone. Any changes you make here will wait until you turn on sync again.',
      'Sign out',
    );
    if (confirmed && mounted) await _controller.signOut(user);
  });

  Future<void> _delete(User user) => _run(() async {
    final confirmed = await _confirm(
      'Delete account?',
      'This permanently deletes your account and the garden saved online. The garden on this phone stays here.',
      'Delete account',
    );
    if (!confirmed || !mounted) return;
    String? password;
    if (user.providerData.any(
      (provider) => provider.providerId == 'password',
    )) {
      final credentials = await _askEmail(
        _EmailAction.confirm,
        email: user.email,
      );
      if (credentials == null || !mounted) return;
      password = credentials.password;
    }
    await _controller.delete(user, password);
  });

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _email(CloudAccount service, _EmailAction action) =>
      _run(() async {
        final credentials = await _askEmail(action);
        if (credentials == null) return;
        final (:email, :password, action: chosenAction) = credentials;
        switch (chosenAction) {
          case _EmailAction.signIn:
            await service.auth.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
          case _EmailAction.create:
            await service.auth.createUserWithEmailAndPassword(
              email: email,
              password: password,
            );
          case _EmailAction.reset:
            await service.auth.sendPasswordResetEmail(email: email);
            if (mounted) {
              setState(
                () => _message = 'Check your email for a password reset link.',
              );
            }
            return;
          case _EmailAction.confirm:
            return;
        }
        if (service.auth.currentUser case final user? when mounted) {
          await _chooseSync(user);
        }
      });

  Future<({String email, String password, _EmailAction action})?> _askEmail(
    _EmailAction action, {
    String? email,
  }) => showDialog(
    context: context,
    builder: (context) => _EmailDialog(action: action, email: email),
  );
}

class _EmailDialog extends StatefulWidget {
  const _EmailDialog({required this.action, this.email});

  final _EmailAction action;
  final String? email;

  @override
  State<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends State<_EmailDialog> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _password = TextEditingController();
  late _EmailAction _action = widget.action;

  void _switchTo(_EmailAction action) {
    _password.clear();
    setState(() => _action = action);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    final label = switch (action) {
      _EmailAction.signIn => 'Sign in',
      _EmailAction.create => 'Create account',
      _EmailAction.reset => 'Send reset link',
      _EmailAction.confirm => 'Confirm password',
    };
    return AlertDialog(
      title: Text(label),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _email,
                readOnly: widget.email != null,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (value) =>
                    value?.contains('@') == true ? null : 'Enter your email',
              ),
              if (action != _EmailAction.reset)
                TextFormField(
                  controller: _password,
                  decoration: const InputDecoration(labelText: 'Password'),
                  obscureText: true,
                  autofillHints: [
                    if (action == _EmailAction.create)
                      AutofillHints.newPassword
                    else
                      AutofillHints.password,
                  ],
                  validator: (value) =>
                      value?.isNotEmpty == true ? null : 'Enter your password',
                ),
              if (widget.action == _EmailAction.signIn)
                if (action == _EmailAction.signIn) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => _switchTo(_EmailAction.create),
                    child: const Text('Create an account'),
                  ),
                  TextButton(
                    onPressed: () => _switchTo(_EmailAction.reset),
                    child: const Text('Reset password'),
                  ),
                ] else
                  TextButton(
                    onPressed: () => _switchTo(_EmailAction.signIn),
                    child: const Text('Back to sign in'),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(context, (
                email: _email.text.trim(),
                password: _password.text,
                action: action,
              ));
            }
          },
          child: Text(label),
        ),
      ],
    );
  }
}
