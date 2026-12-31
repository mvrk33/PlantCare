import 'dart:convert';

import 'backup/snapshot.dart';
import 'db/app_database.dart';

/// Small things that only this phone knows. They stay out of backups.
class DeviceMemory {
  const DeviceMemory(this._db);

  final AppDatabase _db;

  /// Null also for what cannot be read.
  Future<Object?> read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((t) => t.key.equals('$devicePrefix$key'))).getSingleOrNull();
    if (row == null) return null;
    try {
      return jsonDecode(row.value);
    } on FormatException {
      return null;
    }
  }

  Future<void> write(String key, Object? value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(
          key: '$devicePrefix$key',
          value: jsonEncode(value),
        ),
      );
}
