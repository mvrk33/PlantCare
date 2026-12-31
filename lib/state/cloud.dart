import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cloud/cloud_account.dart';
import '../data/cloud/garden_sync.dart';

export '../data/cloud/cloud_account.dart' show CloudAccount;
export '../data/cloud/garden_sync.dart'
    show CloudDeletionPending, GardenChangedOnline;

export 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuthException, User;

final gardenSyncProvider = Provider<GardenSync?>((ref) => null);

final cloudAccountProvider = FutureProvider<CloudAccount?>((ref) {
  if (ref.watch(gardenSyncProvider) == null) return null;
  return CloudAccount.open();
});

final cloudUserProvider = StreamProvider<User?>((ref) async* {
  final account = await ref.watch(cloudAccountProvider.future);
  yield* account?.auth.authStateChanges() ?? Stream.value(null);
});

final cloudEnabledProvider = FutureProvider<bool>((ref) async {
  final user = await ref.watch(cloudUserProvider.future);
  final garden = ref.watch(gardenSyncProvider);
  return user != null && garden != null && await garden.isEnabled(user.uid);
});

final cloudControllerProvider = NotifierProvider<CloudController, CloudStatus>(
  CloudController.new,
);

typedef CloudStatus = ({bool busy, DateTime? syncedAt, Object? error});

class CloudController extends Notifier<CloudStatus> {
  @override
  CloudStatus build() => (busy: false, syncedAt: null, error: null);

  Future<bool> hasGarden(User user) async {
    final account = await ref.read(cloudAccountProvider.future);
    return ref.read(gardenSyncProvider)!.hasGarden(account!.firestore, user);
  }

  Future<void> enable(User user) async {
    await ref.read(gardenSyncProvider)!.enable(user.uid);
    ref.invalidate(cloudEnabledProvider);
    await sync(showError: true);
  }

  Future<void> sync({bool showError = false}) async {
    if (state.busy) return;
    final user = ref.read(cloudUserProvider).value;
    final account = ref.read(cloudAccountProvider).value;
    final garden = ref.read(gardenSyncProvider);
    if (user == null || account == null || garden == null) return;
    state = (busy: true, syncedAt: state.syncedAt, error: null);
    try {
      if (!await garden.isEnabled(user.uid)) return;
      final at = await garden.sync(account.firestore, user);
      state = (busy: true, syncedAt: at, error: null);
    } on Exception catch (error) {
      if (error is CloudDeletionPending) {
        await garden.pause(user.uid);
        ref.invalidate(cloudEnabledProvider);
      }
      state = (busy: true, syncedAt: state.syncedAt, error: error);
      if (showError) rethrow;
    } finally {
      state = (busy: false, syncedAt: state.syncedAt, error: state.error);
    }
  }

  Future<void> signOut(User user) async {
    if (state.busy) return;
    final account = ref.read(cloudAccountProvider).value!;
    state = (busy: true, syncedAt: state.syncedAt, error: state.error);
    try {
      await ref.read(gardenSyncProvider)!.pause(user.uid);
      await account.signOut();
      state = (busy: true, syncedAt: null, error: null);
    } finally {
      ref.invalidate(cloudEnabledProvider);
      state = (busy: false, syncedAt: state.syncedAt, error: state.error);
    }
  }

  Future<void> delete(User user, String? password) async {
    if (state.busy) return;
    final account = ref.read(cloudAccountProvider).value!;
    state = (busy: true, syncedAt: state.syncedAt, error: null);
    try {
      if (!await account.confirmIdentity(user, password)) return;
      await ref.read(gardenSyncProvider)!.deleteGarden(account.firestore, user);
      await account.signOut();
      state = (busy: true, syncedAt: null, error: null);
    } finally {
      ref.invalidate(cloudEnabledProvider);
      state = (busy: false, syncedAt: state.syncedAt, error: state.error);
    }
  }

  Future<void> eraseLocal(Future<void> Function() erase) async {
    if (state.busy) throw const GardenChangedOnline();
    state = (busy: true, syncedAt: state.syncedAt, error: null);
    try {
      await ref.read(gardenSyncProvider)?.forgetLocalState();
      ref.invalidate(cloudEnabledProvider);
      await erase();
    } finally {
      state = (busy: false, syncedAt: null, error: null);
    }
  }
}

final keepGardenSyncedProvider = Provider<void>((ref) {
  final enabled = ref.watch(cloudEnabledProvider).value ?? false;
  if (!enabled) return;
  void sync() => unawaited(ref.read(cloudControllerProvider.notifier).sync());
  final first = Timer(Duration.zero, sync);
  final timer = Timer.periodic(const Duration(minutes: 1), (_) => sync());
  ref.onDispose(() {
    first.cancel();
    timer.cancel();
  });
});
