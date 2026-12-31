import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

export '../data/backup/backups.dart' show Backups, OpenedBackup;
export '../data/backup/sealed_file.dart'
    show CannotOpenException, NewerBackupException, NotABackupException;

/// When this phone last made a backup, and whether to speak of it.
final class BackupMemory {
  const BackupMemory({this.madeAt, this.laterAt});

  factory BackupMemory.fromStored(Object? stored) {
    DateTime? time(String key) {
      final value = stored is Map ? stored[key] : null;
      return value is int && value >= 0 && value <= 8640000000000000
          ? DateTime.fromMillisecondsSinceEpoch(value)
          : null;
    }

    return BackupMemory(madeAt: time('madeAt'), laterAt: time('laterAt'));
  }

  final DateTime? madeAt;
  final DateTime? laterAt;

  Map<String, Object?> toStored() => {
    'madeAt': madeAt?.millisecondsSinceEpoch,
    'laterAt': laterAt?.millisecondsSinceEpoch,
  };

  bool isOlderThan(int days, DateTime now) =>
      madeAt == null || now.difference(madeAt!) >= Duration(days: days);

  /// Once there is something to lose, and not again for two weeks after "Later".
  bool shouldRemind(DateTime now, {required int entries}) =>
      entries >= 15 &&
      isOlderThan(30, now) &&
      (laterAt == null || now.difference(laterAt!) >= const Duration(days: 14));
}

final backupMemoryProvider =
    AsyncNotifierProvider<BackupMemoryNotifier, BackupMemory>(
      BackupMemoryNotifier.new,
    );

class BackupMemoryNotifier extends AsyncNotifier<BackupMemory> {
  static const _key = 'backup';

  @override
  Future<BackupMemory> build() async =>
      BackupMemory.fromStored(await ref.watch(deviceMemoryProvider).read(_key));

  Future<void> _save(BackupMemory memory) async {
    state = AsyncData(memory);
    await ref.read(deviceMemoryProvider).write(_key, memory.toStored());
  }

  Future<void> later() async => _save(
    BackupMemory(
      madeAt: (await future).madeAt,
      laterAt: ref.read(clockProvider)(),
    ),
  );

  /// Makes a backup and lets the user pick its place. False if they went back.
  Future<bool> make(String password) async {
    final backups = ref.read(backupsProvider);
    final file = await backups.make(password, today: ref.read(todayProvider));
    final isSaved = await _handOver(file, 'application/octet-stream');
    if (isSaved) await _save(BackupMemory(madeAt: ref.read(clockProvider)()));
    return isSaved;
  }

  Future<bool> export() async {
    final backups = ref.read(backupsProvider);
    final file = await backups.export(today: ref.read(todayProvider));
    return _handOver(file, 'application/zip');
  }

  Future<bool> _handOver(File file, String type) async {
    try {
      return await ref
          .read(phoneFilesProvider)
          .save(file.path, name: file.uri.pathSegments.last, type: type);
    } finally {
      await ref.read(backupsProvider).clearWork();
    }
  }
}

/// When the data was replaced that can still be brought back, or null.
final replacedAtProvider = FutureProvider.autoDispose<DateTime?>(
  (ref) => ref.watch(backupsProvider).replacedAt(),
);
