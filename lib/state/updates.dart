import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/updates/installer.dart';
import '../data/updates/update_download.dart';
import '../data/updates/update_feed.dart';
import '../data/updates/update_http.dart';
import '../domain/about.dart';
import '../domain/updates.dart';
import 'providers.dart';

final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => const PlatformUpdateInstaller(),
);
final updateFeedProvider = Provider<UpdateFeed>(
  (ref) => const UpdateFeed(UpdateHttp(openConnection)),
);
final updateDownloadProvider = Provider<UpdateDownload>(
  (ref) => const UpdateDownload(UpdateHttp(openConnection)),
);

enum UpdatePhase { idle, looking, downloading, installing }

final class UpdatesView {
  const UpdatesView({
    this.isAvailable = false,
    this.memory = const UpdateMemory(),
    this.phase = UpdatePhase.idle,
    this.release,
    this.part = 0,
    this.problem,
  });

  /// False until the phone has answered, and for copies that others built.
  final bool isAvailable;
  final UpdateMemory memory;
  final UpdatePhase phase;

  /// A newer version for this phone.
  final UpdateRelease? release;

  /// How much of it is here, from 0 to 1.
  final double part;
  final UpdateProblem? problem;

  /// The question whether the app may look by itself.
  bool get shouldAsk => isAvailable && memory.isAllowed == null;

  bool shouldOffer(DateTime now) =>
      isAvailable &&
      memory.isAllowed == true &&
      release != null &&
      memory.mayOffer(release!.version, now);
}

final updatesProvider = NotifierProvider<Updates, UpdatesView>(Updates.new);

class Updates extends Notifier<UpdatesView> {
  static const _key = 'updates';

  /// Only for the copy for checks, see [UpdateSource.of].
  static const _given = String.fromEnvironment('UPDATES');

  UpdatePhone? _phone;
  UpdateSource? _source;
  Cancel? _cancel;

  DateTime _now() => ref.read(clockProvider)();

  @override
  UpdatesView build() {
    ref.onDispose(() => _cancel?.cancel());
    unawaited(_start());
    return const UpdatesView();
  }

  Future<void> _start() async {
    try {
      final phone = await ref.read(updateInstallerProvider).info();
      final source = UpdateSource.of(package: phone.package, given: _given);
      if (source == null || !ref.mounted) return;
      _phone = phone;
      _source = source;
      // What an update left behind, whether it worked or not.
      await ref.read(updateDownloadProvider).clear(Directory(phone.folder));
      final memory = UpdateMemory.fromStored(
        await ref.read(deviceMemoryProvider).read(_key),
      );
      if (!ref.mounted) return;
      state = UpdatesView(
        isAvailable: true,
        memory: memory,
        release: _newest(memory.found == null ? [] : [memory.found]),
      );
    } on MissingPluginException {
      // Not on a phone.
      return;
    } on PlatformException {
      return;
    }
    await lookIfDue();
  }

  /// Never fails: what makes no sense is no update.
  UpdateRelease? _newest(Object? releases) => newestUpdate(
    releases,
    running: AppVersion.tryParse(appVersion)!,
    abis: _phone!.abis,
    source: _source!,
  ).release;

  Future<void> _remember(UpdateMemory memory) =>
      ref.read(deviceMemoryProvider).write(_key, memory.toStored());

  void _show({
    UpdateMemory? memory,
    UpdatePhase phase = UpdatePhase.idle,
    double part = 0,
    UpdateProblem? problem,
  }) {
    if (!ref.mounted) return;
    state = UpdatesView(
      isAvailable: state.isAvailable,
      memory: memory ?? state.memory,
      release: state.release,
      phase: phase,
      part: part,
      problem: problem,
    );
  }

  Future<void> allow(bool isAllowed) async {
    final memory = state.memory.allow(isAllowed);
    _show(memory: memory);
    await _remember(memory);
    await lookIfDue();
  }

  Future<void> notNow() async {
    final release = state.release;
    if (release == null) return;
    final memory = state.memory.notNow(release.version, _now());
    _show(memory: memory);
    await _remember(memory);
  }

  Future<void> lookIfDue() async {
    if (state.isAvailable &&
        state.phase == UpdatePhase.idle &&
        state.memory.mayLook(_now())) {
      await look(isQuiet: true);
    }
  }

  /// Asked for by the user, unless it [isQuiet]. Then a failure is not told.
  Future<void> look({bool isQuiet = false}) async {
    final source = _source;
    if (source == null || state.phase != UpdatePhase.idle) return;
    _show(phase: UpdatePhase.looking);
    final cancel = _cancel = Cancel();
    try {
      final answer = await ref
          .read(updateFeedProvider)
          .read(source, cancel: cancel);
      final release = _newest(answer);
      final memory = state.memory.answered(_now(), release);
      if (!ref.mounted) return;
      state = UpdatesView(isAvailable: true, memory: memory, release: release);
      await _remember(memory);
    } on UpdateCancelled {
      _show();
    } on UpdateException catch (error) {
      await _failed(error.problem, isQuiet);
    } on FormatException {
      await _failed(UpdateProblem.unexpected, isQuiet);
    }
  }

  Future<void> _failed(UpdateProblem problem, bool isQuiet) async {
    if (!ref.mounted) return;
    final memory = state.memory.tried(_now());
    _show(memory: memory, problem: isQuiet ? null : problem);
    await _remember(memory);
  }

  void stop() => _cancel?.cancel();

  /// Downloads, checks, and hands over to Android, which asks the user.
  Future<void> install() async {
    final release = state.release;
    final phone = _phone;
    if (release == null || phone == null || state.phase != UpdatePhase.idle) {
      return;
    }
    final installer = ref.read(updateInstallerProvider);
    final download = ref.read(updateDownloadProvider);
    final folder = Directory(phone.folder);
    final cancel = _cancel = Cancel();
    _show(phase: UpdatePhase.downloading);
    UpdateProblem? problem;
    try {
      if (!(await installer.info()).canInstall && !await installer.allow()) {
        return _show(problem: UpdateProblem.blocked);
      }
      final file = await download.fetch(
        release.file,
        source: _source!,
        folder: folder,
        cancel: cancel,
        onProgress: (received) {
          final part = received / release.file.size;
          // Not for every piece, as each draws the page again.
          if (part - state.part >= 0.01 || part == 1) {
            _show(phase: UpdatePhase.downloading, part: part);
          }
        },
      );
      if (!ref.mounted) return;
      _show(phase: UpdatePhase.installing, part: 1);
      final wrong = await installer.check(file.path);
      if (wrong != null) {
        problem = problemOfCode(wrong);
      } else {
        // When it works, this app ends here and the new one starts.
        final code = await installer.install(
          file.path,
          sha256: release.file.sha256,
        );
        if (code != 'cancelled') problem = problemOfCode(code);
      }
    } on UpdateCancelled {
      problem = null;
    } on UpdateException catch (error) {
      problem = error.problem;
    } on PlatformException {
      problem = UpdateProblem.unexpected;
    }
    await download.clear(folder);
    _show(problem: problem);
  }
}
