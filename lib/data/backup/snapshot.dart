import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../db/app_database.dart';
import '../plant_store.dart';
import 'sealed_file.dart';

/// Everything in the database as JSON, by table and column.
typedef Tables = Map<String, List<Map<String, Object?>>>;

/// Settings with such a key mean nothing on another phone.
const devicePrefix = 'device.';

/// Parents before children, as those point to them.
List<TableInfo<Table, Object?>> _inOrder(AppDatabase db) => [
  db.spaces,
  db.plants,
  db.careRules,
  db.careEvents,
  db.photos,
  db.settings,
];

/// Without what was removed, unless [withRemoved].
Future<Tables> readTables(
  AppDatabase db, {
  bool withRemoved = false,
}) => db.transaction(() async {
  final tables = <String, List<Map<String, Object?>>>{};
  for (final table in _inOrder(db)) {
    final columns = [for (final c in table.$columns) c.$name];
    final conditions = [
      if (table == db.settings) "key NOT LIKE '$devicePrefix%'",
      if (!withRemoved && columns.contains('deleted_at')) 'deleted_at IS NULL',
      if (!withRemoved && columns.contains('plant_id'))
        'plant_id IN (SELECT id FROM plants WHERE deleted_at IS NULL)',
    ];
    final rows = await db
        .customSelect(
          'SELECT ${columns.join(', ')} FROM ${table.actualTableName}'
          '${conditions.isEmpty ? '' : ' WHERE ${conditions.join(' AND ')}'}'
          // As they were entered, which settles the order within a day.
          ' ORDER BY rowid',
        )
        .get();
    tables[table.actualTableName] = [
      for (final row in rows) {...row.data},
    ];
  }
  if (!withRemoved) {
    final spaces = {for (final row in tables['spaces']!) row['id']};
    for (final plant in tables['plants']!) {
      if (!spaces.contains(plant['space_id'])) plant['space_id'] = null;
    }
  }
  return tables;
});

/// Replaces everything but the settings of this phone, all or nothing.
Future<void> writeTables(AppDatabase db, Tables tables) async {
  await db.transaction(() async {
    final all = _inOrder(db);
    for (final table in all.reversed) {
      await db.customStatement(
        'DELETE FROM ${table.actualTableName}'
        '${table == db.settings ? " WHERE key NOT LIKE '$devicePrefix%'" : ''}',
      );
    }
    for (final table in all) {
      // The names come from the app and never from a file.
      final columns = [for (final c in table.$columns) c.$name];
      final insert =
          'INSERT INTO ${table.actualTableName} (${columns.join(', ')}) '
          'VALUES (${List.filled(columns.length, '?').join(', ')})';
      for (final row in tables[table.actualTableName]!) {
        await db.customStatement(insert, [
          for (final column in columns) row[column],
        ]);
      }
    }
  });
  db.notifyUpdates({
    for (final table in db.allTables) TableUpdate.onTable(table),
  });
}

Future<void> eraseTables(AppDatabase db) async {
  await writeTables(db, {
    for (final table in _inOrder(db)) table.actualTableName: const [],
  });
}

/// Makes sense of what a file holds. It is tried in a database of its own
/// first, with all its rules, before anything on the phone changes.
Future<Tables> checkedTables(Object? json, int schema) async {
  final trial = AppDatabase(NativeDatabase.memory());
  try {
    if (schema > trial.schemaVersion) throw const NewerBackupException();
    if (schema != trial.schemaVersion || json is! Map) {
      throw const NotABackupException();
    }
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in _inOrder(trial)) {
      final columns = {for (final c in table.$columns) c.$name};
      final rows = json[table.actualTableName];
      if (rows is! List) throw const NotABackupException();
      tables[table.actualTableName] = [
        for (final row in rows)
          if (row is Map<String, Object?> &&
              row.keys.every(columns.contains) &&
              row.values.every((v) => v == null || v is num || v is String))
            row
          else
            throw const NotABackupException(),
      ];
    }
    await writeTables(trial, tables);
    await PlantStore(trial).readGarden();
    return tables;
  } on NewerBackupException {
    rethrow;
  } on Object {
    throw const NotABackupException();
  } finally {
    await trial.close();
  }
}

/// The files that [tables] point to.
Set<String> photoNamesOf(Tables tables) => {
  for (final photo in tables['photos']!) ...[
    photo['file']! as String,
    photo['thumbnail']! as String,
  ],
};
