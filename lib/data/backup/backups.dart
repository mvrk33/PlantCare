import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import '../../domain/about.dart';
import '../../domain/calendar_day.dart';
import '../../domain/care_history.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';
import '../db/app_database.dart';
import '../photo_files.dart';
import '../plant_store.dart';
import 'sealed_file.dart';
import 'snapshot.dart';

/// A backup that was opened and checked, and changed nothing yet.
final class OpenedBackup {
  const OpenedBackup._(this._tables, this._photos, this.madeAt);

  final Tables _tables;

  /// Where its photos wait.
  final Directory _photos;
  final DateTime madeAt;

  int get plants => _tables['plants']!.length;
  int get entries => _tables['care_events']!.length;
  int get photos => _tables['photos']!.length;
}

/// Makes and restores backups, exports, and erases.
class Backups {
  Backups(
    this._db,
    this._photos, {
    required this.work,
    required this.home,
    this.cost = PasswordCost.standard,
  });

  final AppDatabase _db;
  final PhotoFiles _photos;

  /// For files that are only needed for a moment.
  final Directory work;

  /// Where the data itself lies.
  final Directory home;
  final PasswordCost cost;

  static const leastPassword = 8;
  static const _dataName = 'data.json';
  static const _mostData = 128 * 1024 * 1024;
  static const _mostPhoto = 64 * 1024 * 1024;

  /// The only names that are taken from a file, so none can lead elsewhere.
  static final _photoName = RegExp(r'^[0-9a-f-]{36}(_small)?\.jpg$');

  File get _before => File(p.join(home.path, 'before_restore.json'));

  Future<Directory> _fresh(String name) async {
    final folder = Directory(p.join(work.path, name));
    if (await folder.exists()) await folder.delete(recursive: true);
    return folder.create(recursive: true);
  }

  // Making

  Future<File> make(
    String password, {
    required CalendarDay today,
    DateTime? now,
  }) async {
    if (password.length < leastPassword) {
      throw ArgumentError('The password is too short');
    }
    final tables = await readTables(_db);
    final data = _encode(tables, now ?? DateTime.now());
    final folder = await _fresh('backup');
    final target = p.join(folder.path, 'plantcare-$today.plantcare');
    final photos = [
      for (final name in photoNamesOf(tables))
        if (_photoName.hasMatch(name)) (name, _photos.pathOf(name)),
    ];
    final cost = this.cost;
    await Isolate.run(() => _write(target, password, cost, data, photos));
    return File(target);
  }

  Uint8List _encode(Tables tables, DateTime now) => utf8.encode(
    jsonEncode({
      'app': 'plantcare',
      'version': appVersion,
      'schema': _db.schemaVersion,
      'madeAt': now.toUtc().millisecondsSinceEpoch,
      'tables': tables,
    }),
  );

  /// Inside, one file after the other: the length of the name in two bytes, the
  /// name, the length of the file in eight, the file. A name without letters is
  /// the end.
  static Future<void> _write(
    String target,
    String password,
    PasswordCost cost,
    Uint8List data,
    List<(String, String)> photos,
  ) async {
    final out = File(target).openSync(mode: FileMode.write);
    try {
      final writer = await SealedWriter.create(out, password, cost: cost);
      Future<void> head(String name, int size) async {
        final bytes = utf8.encode(name);
        await writer.add(
          (ByteData(2)..setUint16(0, bytes.length)).buffer.asUint8List(),
        );
        await writer.add(bytes);
        await writer.add(
          (ByteData(8)..setUint64(0, size)).buffer.asUint8List(),
        );
      }

      await head(_dataName, data.length);
      await writer.add(data);
      for (final (name, path) in photos) {
        final file = File(path);
        // A photo that is gone must not stop the backup of all the others.
        if (!file.existsSync()) continue;
        final input = file.openSync();
        try {
          final size = input.lengthSync();
          await head(name, size);
          for (var left = size; left > 0;) {
            final piece = input.readSync(
              left < SealedFormat.piece ? left : SealedFormat.piece,
            );
            if (piece.isEmpty) throw FileSystemException('ended early', path);
            await writer.add(piece);
            left -= piece.length;
          }
        } finally {
          input.closeSync();
        }
      }
      await writer.add(Uint8List(2));
      await writer.close();
      out.flushSync();
    } finally {
      out.closeSync();
    }
  }

  // Restoring

  /// Opens and checks all of a backup. Nothing on the phone changes.
  Future<OpenedBackup> open(String path, String password) async {
    final folder = await _fresh('restore');
    try {
      final target = folder.path;
      final data = await Isolate.run(() => _read(path, password, target));
      final Object? json;
      try {
        json = jsonDecode(utf8.decode(data));
      } on FormatException {
        throw const NotABackupException();
      }
      if (json
          case {
            'app': 'plantcare',
            'schema': final int schema,
            'madeAt': final int madeAt,
            'tables': final Object? tables,
          }
          when madeAt >= 0 && madeAt < 253402300800000) {
        return OpenedBackup._(
          await checkedTables(tables, schema),
          folder,
          DateTime.fromMillisecondsSinceEpoch(madeAt),
        );
      }
      throw const NotABackupException();
    } on Object {
      await _delete(folder);
      rethrow;
    }
  }

  static Future<Uint8List> _read(
    String path,
    String password,
    String folder,
  ) async {
    final file = File(path).openSync();
    try {
      final reader = await SealedReader.open(file, password);
      Future<(String, int)?> head() async {
        final length = (await reader.exactly(2)).buffer.asByteData();
        final size = length.getUint16(0);
        if (size == 0) return null;
        if (size > 100) throw const NotABackupException();
        final name = latin1.decode(await reader.exactly(size));
        final bytes = await reader.exactly(8);
        return (name, bytes.buffer.asByteData().getInt64(0));
      }

      final first = await head();
      if (first == null ||
          first.$1 != _dataName ||
          first.$2 < 0 ||
          first.$2 > _mostData) {
        throw const NotABackupException();
      }
      final data = await reader.exactly(first.$2);
      while (true) {
        final next = await head();
        if (next == null) break;
        final (name, size) = next;
        if (!_photoName.hasMatch(name) || size < 0 || size > _mostPhoto) {
          throw const NotABackupException();
        }
        final out = File(p.join(folder, name)).openSync(mode: FileMode.write);
        try {
          for (var left = size; left > 0;) {
            final piece = await reader.some(left);
            if (piece.isEmpty) throw const NotABackupException();
            out.writeFromSync(piece);
            left -= piece.length;
          }
        } finally {
          out.closeSync();
        }
      }
      // Until its marked end, or a part could be missing.
      if ((await reader.some(1)).isNotEmpty) throw const NotABackupException();
      return data;
    } finally {
      file.closeSync();
    }
  }

  /// Puts [backup] in the place of what is here. That is kept for a while, see
  /// [bringBack]. Stopped at any point, either the old or the new is complete.
  Future<void> restore(OpenedBackup backup) async {
    await _keepForLater();
    await _photos.folder.create(recursive: true);
    // Names are never used twice, so nothing is overwritten.
    await for (final photo in backup._photos.list()) {
      if (photo is! File) continue;
      final target = _photos.pathOf(p.basename(photo.path));
      if (!await File(target).exists()) await _move(photo, target);
    }
    await writeTables(_db, backup._tables);
    await _delete(backup._photos);
  }

  /// Under its name only once it is whole.
  static Future<void> _move(File from, String to) async {
    try {
      await from.rename(to);
    } on FileSystemException {
      // The two folders can be on different storage.
      final part = await from.copy('$to.part');
      await part.rename(to);
    }
  }

  Future<void> _keepForLater() async {
    final tables = await readTables(_db, withRemoved: true);
    if (tables['plants']!.isEmpty) return;
    final part = File('${_before.path}.part');
    await part.writeAsBytes(_encode(tables, DateTime.now()), flush: true);
    await part.rename(_before.path);
  }

  /// When the data was replaced that can still be brought back.
  Future<DateTime?> replacedAt() async =>
      await _before.exists() ? _before.lastModified() : null;

  /// Exchanges what is here with what was here before the last restore.
  Future<void> bringBack() async {
    final json =
        jsonDecode(await _before.readAsString()) as Map<String, Object?>;
    final tables = await checkedTables(json['tables'], json['schema']! as int);
    await _keepForLater();
    await writeTables(_db, tables);
  }

  /// The photos that [bringBack] needs. Forgets them after a while.
  Future<Set<String>> neededPhotos({DateTime? now}) async {
    final since = await replacedAt();
    if (since == null) return const {};
    if ((now ?? DateTime.now()).difference(since) > PlantStore.keepRemoved) {
      await _before.delete();
      return const {};
    }
    final json =
        jsonDecode(await _before.readAsString()) as Map<String, Object?>;
    return {
      for (final photo in (json['tables']! as Map)['photos'] as List) ...[
        (photo as Map)['file'] as String,
        photo['thumbnail'] as String,
      ],
    };
  }

  // Export

  /// A ZIP that every computer can read. It is not encrypted.
  Future<File> export({required CalendarDay today}) async {
    final garden = await PlantStore(_db).readGarden();
    final folder = await _fresh('export');
    final target = p.join(folder.path, 'plantcare-$today.zip');
    final texts = {
      'plants.csv': _csv([
        const [
          'name',
          'scientific_name',
          'space',
          'grows_in',
          'status',
          'with_you_since',
          'water_rule',
          'fertiliser_every_days',
          'notes',
        ],
        for (final plant in garden.plants)
          [
            plant.name,
            plant.scientificName,
            garden.space(plant.spaceId)?.name,
            plant.growsIn.name,
            plant.status.name,
            plant.acquiredOn,
            _ruleText(plant.currentRule(CareKind.water)),
            switch (plant.currentRule(CareKind.feed)) {
              IntervalRule(:final ideal) => ideal,
              _ => null,
            },
            plant.notes,
          ],
      ]),
      'spaces.csv': _csv([
        const ['name', 'kind'],
        for (final space in garden.spaces) [space.name, space.kind.name],
      ]),
      'history.csv': _csv([
        const ['day', 'plant', 'care', 'action', 'soil', 'postponed_to'],
        for (final plant in garden.plants)
          for (final HistoryEntry(:care, :event) in plant.history)
            [
              event.day,
              plant.name,
              care.name,
              event.action.name,
              event.soil?.name ??
                  (event.action == CareAction.stillMoist ? 'moist' : null),
              event.until,
            ],
      ]),
    };
    final photos = <(String, String)>[];
    for (final (index, plant) in garden.plants.indexed) {
      // Numbers keep plants with the same name apart.
      final safe = plant.name
          .replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '')
          .trim();
      for (final (at, photo) in plant.photos.indexed) {
        photos.add((
          'photos/${index + 1} $safe/${photo.takenOn} ${at + 1}.jpg',
          _photos.pathOf(photo.file),
        ));
      }
    }
    await Isolate.run(() => _zip(target, texts, photos));
    return File(target);
  }

  static Future<void> _zip(
    String target,
    Map<String, String> texts,
    List<(String, String)> photos,
  ) async {
    final zip = ZipFileEncoder()..create(target);
    for (final MapEntry(key: name, value: text) in texts.entries) {
      // The mark at the start tells spreadsheets that it is UTF-8.
      zip.addArchiveFile(ArchiveFile.string(name, '\uFEFF$text'));
    }
    for (final (name, path) in photos) {
      final file = File(path);
      if (file.existsSync()) {
        await zip.addFile(file, name, ZipFileEncoder.store);
      }
    }
    await zip.close();
  }

  static String _ruleText(CareRule? rule) => switch (rule) {
    null => '',
    WeekdayRule(:final weekdays) =>
      'weekdays ${([...weekdays]..sort()).join(' ')}',
    IntervalRule(:final ideal) => 'every $ideal days',
    CheckRule(:final dryness, :final days) =>
      'soil ${dryness.name}, about ${days.round()} days',
  };

  static String _csv(List<List<Object?>> rows) =>
      [for (final row in rows) row.map(_cell).join(','), ''].join('\r\n');

  static String _cell(Object? value) {
    var text = '${value ?? ''}';
    // A spreadsheet would run these.
    if (value is String && RegExp(r'^[=+\-@\t\r]').hasMatch(text)) {
      text = "'$text";
    }
    return RegExp('[",\r\n]').hasMatch(text)
        ? '"${text.replaceAll('"', '""')}"'
        : text;
  }

  // Erasing

  Future<void> eraseEverything() async {
    await eraseTables(_db);
    await _delete(_before);
    await _delete(_photos.folder);
    await clearWork();
  }

  /// Files that were handed over already.
  Future<void> clearWork() async {
    for (final name in ['backup', 'restore', 'export']) {
      await _delete(Directory(p.join(work.path, name)));
    }
  }

  static Future<void> _delete(FileSystemEntity entity) async {
    if (await entity.exists()) await entity.delete(recursive: true);
  }
}
