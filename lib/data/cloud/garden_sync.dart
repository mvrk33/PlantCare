import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show Uint8List, mapEquals;
import 'package:path/path.dart' as p;

import '../backup/snapshot.dart';
import '../db/app_database.dart';
import '../device_memory.dart';
import '../photo_files.dart';
import '../plant_store.dart';

typedef _Row = Map<String, Object?>;
typedef _Key = ({String kind, String id});

const _kinds = {
  'spaces': 'spaces',
  'plants': 'plants',
  'rules': 'care_rules',
  'care': 'care_events',
  'photos': 'photos',
  'settings': 'settings',
};
const _server = GetOptions(source: Source.server);
const _maxPicture = 409600;

final class CloudDeletionPending implements Exception {
  const CloudDeletionPending();
}

final class GardenChangedOnline implements Exception {
  const GardenChangedOnline();
}

class _Record {
  const _Record(this.version, this.row, [this.picture]);

  factory _Record.fromDocument(Map<String, dynamic> data) {
    final row = data['row'];
    final picture = data['picture'] as Blob?;
    return _Record(
      data['updatedAt'] as int,
      row == null ? null : Map<String, Object?>.from(row as Map),
      picture?.bytes,
    );
  }

  final int version;
  final _Row? row;
  final Uint8List? picture;

  Map<String, Object?> toDocument() => {
    'updatedAt': version,
    'savedAt': FieldValue.serverTimestamp(),
    'row': row,
    if (picture != null) 'picture': Blob(picture!),
  };
}

/// Exchanges individual rows with one account. Drift remains the source for
/// the planner and every local edit, including edits made without a connection.
class GardenSync {
  GardenSync(this._db, this._photos) : _memory = DeviceMemory(_db);

  final AppDatabase _db;
  final PhotoFiles _photos;
  final DeviceMemory _memory;

  String _consent(String uid) => 'sync.accepted.$uid';
  String _baseline(String uid) => 'sync.baseline.$uid';
  String _lastSync(String uid) => 'sync.last.$uid';
  Future<bool> isEnabled(String uid) async =>
      await _memory.read(_consent(uid)) == true;
  Future<void> enable(String uid) => _memory.write(_consent(uid), true);
  Future<void> pause(String uid) => _memory.write(_consent(uid), false);

  Future<DateTime?> lastSync(String uid) async {
    final saved = await _memory.read(_lastSync(uid));
    return saved is String ? DateTime.tryParse(saved)?.toLocal() : null;
  }

  Future<void> recordSync(String uid, DateTime at) =>
      _memory.write(_lastSync(uid), at.toUtc().toIso8601String());

  Future<void> forgetLocalState() async {
    await (_db.delete(
      _db.settings,
    )..where((row) => row.key.like('${devicePrefix}sync.%'))).go();
  }

  DocumentReference<Map<String, dynamic>> _garden(
    FirebaseFirestore cloud,
    User user,
  ) => cloud.collection('gardens').doc(user.uid);

  Future<bool> hasGarden(FirebaseFirestore cloud, User user) async {
    final root = _garden(cloud, user);
    final profile = (await root.get(_server)).data();
    if (profile?['deleting'] == true) throw const CloudDeletionPending();
    final collections = await Future.wait([
      for (final kind in _kinds.keys)
        root.collection(kind).limit(1).get(_server),
    ]);
    return collections.any((result) => result.docs.isNotEmpty);
  }

  Future<DateTime> sync(FirebaseFirestore cloud, User user) async {
    final root = _garden(cloud, user);
    final profile = (await root.get(_server)).data();
    if (profile?['deleting'] == true) throw const CloudDeletionPending();
    var revision = profile?['revision'] as String?;
    final stored = await _memory.read(_baseline(user.uid));
    final previous = _readBaseline(stored);
    final useBaseline =
        revision != null && stored is Map && stored['revision'] == revision;
    final remote = useBaseline ? previous : await _readRemote(root);
    final tables = await readTables(_db, withRemoved: true);
    final local = _rows(tables);
    final writes = <_Key, _Record>{};
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final key in {...local.keys, ...previous.keys}) {
      final row = _payload(key, local[key]);
      final old = previous[key];
      final other = remote[key];
      if (mapEquals(row, old?.row) || mapEquals(row, other?.row)) continue;
      final editedAt = row?['updated_at'] as int? ?? now;
      // With edits on both phones, retain the newer version. A phone that
      // already saw the server version can edit it even if its clock is slow.
      if (other != null &&
          old?.version != other.version &&
          other.version >= editedAt) {
        continue;
      }
      final version = other != null && other.version >= editedAt
          ? other.version + 1
          : editedAt;
      Uint8List? picture;
      if (key.kind == 'photos' && row != null) {
        picture = await _picture(local[key]!) ?? other?.picture;
        if (picture == null && useBaseline && other?.row != null) {
          final document = await root
              .collection(key.kind)
              .doc(key.id)
              .get(_server);
          picture = (document.data()?['picture'] as Blob?)?.bytes;
        }
      }
      writes[key] = _Record(version, row, picture);
    }
    if (useBaseline && writes.isEmpty) return DateTime.now();
    final entries = writes.entries.toList();
    for (
      var offset = 0;
      offset < entries.length || (offset == 0 && profile == null);
      offset += 10
    ) {
      final batch = entries.skip(offset).take(10).toList();
      final nextRevision = PlantStore.newId();
      await cloud.runTransaction((transaction) async {
        final current = await transaction.get(root);
        if (current.data()?['deleting'] == true) {
          throw const CloudDeletionPending();
        }
        if (current.data()?['revision'] != revision) {
          throw const GardenChangedOnline();
        }
        for (final entry in batch) {
          final ref = root.collection(entry.key.kind).doc(entry.key.id);
          final existing = await transaction.get(ref);
          if (existing.data()?['updatedAt'] != remote[entry.key]?.version) {
            throw const GardenChangedOnline();
          }
        }
        for (final entry in batch) {
          transaction.set(
            root.collection(entry.key.kind).doc(entry.key.id),
            entry.value.toDocument(),
          );
        }
        transaction.set(root, {
          'name': user.displayName,
          'email': user.email,
          'revision': nextRevision,
          'savedAt': FieldValue.serverTimestamp(),
        });
      });
      revision = nextRevision;
    }
    final merged = {...remote, ...writes};
    await _db.transaction(() async {
      final current = _rows(await readTables(_db, withRemoved: true));
      final result = {...current};
      for (final key in {...local.keys, ...merged.keys}) {
        // A garden edit can finish while Firestore is responding.
        if (!mapEquals(current[key], local[key])) continue;
        final record = merged[key];
        final row = record?.row;
        if (row == null) {
          result.remove(key);
        } else if (key.kind == 'photos') {
          result[key] = await _restorePhoto(key, record!, current[key]);
        } else {
          result[key] = row;
        }
      }
      final resolved = _tables(result);
      if (!_sameRows(_rows(resolved), current)) {
        await writeTables(_db, resolved);
        await PlantStore(_db).readGarden();
      }
      await _memory.write(_baseline(user.uid), {
        'revision': revision,
        'records': [
          for (final entry in merged.entries)
            [
              entry.key.kind,
              entry.key.id,
              entry.value.version,
              entry.value.row,
            ],
        ],
      });
    });
    return DateTime.now();
  }

  /// The deletion marker blocks writes from another signed-in phone while
  /// collections are emptied. It can be retried after a lost connection.
  Future<void> deleteGarden(FirebaseFirestore cloud, User user) async {
    await pause(user.uid);
    final root = _garden(cloud, user);
    await cloud.runTransaction((transaction) async {
      transaction.set(root, {
        'deleting': true,
        'savedAt': FieldValue.serverTimestamp(),
      });
    });
    for (final kind in _kinds.keys) {
      while (true) {
        final page = await root.collection(kind).limit(100).get(_server);
        if (page.docs.isEmpty) break;
        final batch = cloud.batch();
        for (final doc in page.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await _memory.write(_baseline(user.uid), null);
    await _memory.write(_lastSync(user.uid), null);
    await user.delete();
  }

  Future<Map<_Key, _Record>> _readRemote(
    DocumentReference<Map<String, dynamic>> root,
  ) async {
    final collections = await Future.wait([
      for (final kind in _kinds.keys) root.collection(kind).get(_server),
    ]);
    return {
      for (final (index, kind) in _kinds.keys.indexed)
        for (final doc in collections[index].docs)
          (kind: kind, id: doc.id): _Record.fromDocument(doc.data()),
    };
  }

  Map<_Key, _Record> _readBaseline(Object? value) {
    final records = value is Map ? value['records'] : null;
    if (records is! List) return {};
    return {
      for (final item in records.cast<List>())
        (kind: item[0] as String, id: item[1] as String): _Record(
          item[2] as int,
          (item[3] as Map?)?.cast<String, Object?>(),
        ),
    };
  }

  static String _id(String kind, _Row row) => switch (kind) {
    'rules' => '${row['plant_id']}_${row['care']}',
    'settings' => row['key'] as String,
    _ => row['id'] as String,
  };

  static Map<_Key, _Row> _rows(Tables tables) => {
    for (final entry in _kinds.entries)
      for (final row in tables[entry.value]!)
        (kind: entry.key, id: _id(entry.key, row)): row,
  };

  static _Row? _payload(_Key key, _Row? row) {
    if (row == null || key.kind != 'photos') return row;
    return {...row}
      ..remove('file')
      ..remove('thumbnail');
  }

  static Tables _tables(Map<_Key, _Row> rows) {
    final spaces = <String>{};
    final plants = <String>{};
    final tables = <String, List<_Row>>{};
    for (final entry in _kinds.entries) {
      final table = tables[entry.value] = [];
      for (final record in rows.entries) {
        if (record.key.kind != entry.key) continue;
        final row = record.value;
        if (row.containsKey('plant_id') && !plants.contains(row['plant_id'])) {
          continue;
        }
        switch (entry.key) {
          case 'spaces':
            spaces.add(record.key.id);
          case 'plants':
            plants.add(record.key.id);
            if (!spaces.contains(row['space_id'])) {
              table.add({...row, 'space_id': null});
              continue;
            }
        }
        table.add(row);
      }
      if (entry.key == 'care') {
        // Preserve the within-day entry order on a phone that restores.
        table.sort((a, b) {
          final byTime = (a['created_at'] as int).compareTo(
            b['created_at'] as int,
          );
          return byTime == 0
              ? (a['id'] as String).compareTo(b['id'] as String)
              : byTime;
        });
      }
    }
    return tables;
  }

  static bool _sameRows(Map<_Key, _Row> a, Map<_Key, _Row> b) =>
      a.length == b.length &&
      a.entries.every((entry) => mapEquals(entry.value, b[entry.key]));

  Future<Uint8List?> _picture(_Row row) async {
    final name = row['thumbnail'] as String;
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.jpg$').hasMatch(name)) return null;
    final file = File(_photos.pathOf(name));
    if (!await file.exists() || await file.length() > _maxPicture) return null;
    final bytes = await file.readAsBytes();
    return bytes.length <= _maxPicture ? bytes : null;
  }

  Future<_Row> _restorePhoto(_Key key, _Record record, _Row? existing) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(key.id)) {
      throw const FormatException('Invalid photo ID');
    }
    if (existing != null && await _picture(existing) != null) {
      return {
        ...record.row!,
        'file': existing['file'],
        'thumbnail': existing['thumbnail'],
      };
    }
    final name = 'cloud_${key.id}_${record.version}.jpg';
    if (record.picture case final bytes?) {
      if (bytes.length > _maxPicture) {
        throw const FormatException('Invalid picture size');
      }
      final target = File(_photos.pathOf(name));
      if (!await target.exists() || await target.length() != bytes.length) {
        await _photos.folder.create(recursive: true);
        final temporary = File(p.join(_photos.folder.path, '$name.part'));
        await temporary.writeAsBytes(bytes, flush: true);
        await temporary.rename(target.path);
      }
    }
    return {...record.row!, 'file': name, 'thumbnail': name};
  }
}
