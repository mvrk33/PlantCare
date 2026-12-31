import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_history.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// The data was written by a newer version of the app.
final class NewerDatabaseException implements Exception {
  const NewerDatabaseException(this.found, this.known);

  final int found;
  final int known;

  @override
  String toString() =>
      'The data has version $found, but this app only knows $known.';
}

@DriftDatabase(
  tables: [Spaces, Plants, CareRules, CareEvents, Photos, Settings],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// A file that cannot be opened is left alone and never replaced.
  AppDatabase.file(File file) : super(NativeDatabase.createInBackground(file));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => transaction(m.createAll),
    onUpgrade: (m, from, to) async {
      if (from > to) throw NewerDatabaseException(from, to);
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
