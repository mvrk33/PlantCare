import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/data/cloud/garden_sync.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/state/cloud.dart';

void main() {
  test(
    'sync starts after a successful restore and stops before local replacement',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final folder = await Directory.systemTemp.createTemp('plantcare-sync');
      final photos = PhotoFiles(folder);
      final garden = _Garden(db, photos);
      final user = _User();
      final account = CloudAccount(_Auth(user), _Firestore());
      final container = ProviderContainer(
        overrides: [
          cloudAccountProvider.overrideWith((_) => account),
          gardenSyncProvider.overrideWithValue(garden),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
        await folder.delete(recursive: true);
      });
      await container.read(cloudAccountProvider.future);
      final controller = container.read(cloudControllerProvider.notifier);

      await expectLater(
        controller.enable(user),
        throwsA(isA<SocketException>()),
      );
      expect(await garden.isEnabled(user.uid), isFalse);
      expect(await garden.lastSync(user.uid), isNull);

      await controller.enable(user);
      expect(await garden.isEnabled(user.uid), isTrue);
      final reopened = GardenSync(db, photos);
      expect((await reopened.lastSync(user.uid))?.toUtc(), _Garden.syncedAt);

      await controller.replaceLocal(() async {
        expect(await reopened.isEnabled(user.uid), isFalse);
        expect(await reopened.lastSync(user.uid), isNull);
      });
    },
  );
}

class _Garden extends GardenSync {
  _Garden(super.db, super.photos);

  static final syncedAt = DateTime.utc(2027, 1, 1, 10);
  bool _first = true;

  @override
  Future<DateTime> sync(FirebaseFirestore cloud, User user) async {
    if (_first) {
      _first = false;
      throw const SocketException('Offline');
    }
    return syncedAt;
  }
}

class _User implements User {
  @override
  String get uid => 'account';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements FirebaseAuth {
  _Auth(this.currentUser);

  @override
  final User currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Firestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
