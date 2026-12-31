import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/data/db/app_database.dart';
import 'package:plantcare/data/device_memory.dart';
import 'package:plantcare/domain/updates.dart';
import 'package:plantcare/state/providers.dart';
import 'package:plantcare/state/updates.dart';

import '../data/updates/fake_installer.dart';
import '../data/updates/fake_updates.dart';

void main() {
  late Directory folder;
  late AppDatabase db;
  late FakeInstaller installer;
  late FakeUpdateFeed feed;
  late FakeUpdateDownload download;
  late DateTime now;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('plantcare');
    db = AppDatabase(NativeDatabase.memory());
    installer = FakeInstaller(folder);
    feed = FakeUpdateFeed([releaseOf('9.1.0'), releaseOf('9.0.0')]);
    download = FakeUpdateDownload();
    now = DateTime(2027, 1, 20, 12);
  });
  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  /// The app, started anew with what the phone remembers.
  Future<ProviderContainer> start() async {
    final container = ProviderContainer.test(
      overrides: [
        deviceMemoryProvider.overrideWithValue(DeviceMemory(db)),
        clockProvider.overrideWithValue(() => now),
        updateInstallerProvider.overrideWithValue(installer),
        updateFeedProvider.overrideWithValue(feed),
        updateDownloadProvider.overrideWithValue(download),
      ],
    );
    container.listen(updatesProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  UpdatesView view(ProviderContainer app) => app.read(updatesProvider);
  Updates updates(ProviderContainer app) => app.read(updatesProvider.notifier);

  test('nothing is asked of the internet before a yes', () async {
    var app = await start();
    expect(view(app).shouldAsk, isTrue);
    expect(feed.asked, 0);
    await updates(app).allow(false);
    await pumpEventQueue();
    app = await start();
    now = now.add(const Duration(days: 9));
    await updates(app).lookIfDue();
    expect(feed.asked, 0);
    expect(view(app).shouldAsk, isFalse);
  });

  test('a yes looks at once, then once a day', () async {
    var app = await start();
    await updates(app).allow(true);
    expect(feed.asked, 1);
    expect('${view(app).release!.version}', '9.1.0');
    expect(view(app).shouldOffer(now), isTrue);
    app = await start();
    // Still known, without asking again.
    expect(feed.asked, 1);
    expect('${view(app).release!.version}', '9.1.0');
    now = now.add(const Duration(days: 1));
    await updates(app).lookIfDue();
    expect(feed.asked, 2);
  });

  test('"Not now" is respected, also after a restart', () async {
    var app = await start();
    await updates(app).allow(true);
    await updates(app).notNow();
    app = await start();
    expect(view(app).shouldOffer(now), isFalse);
    expect(view(app).release, isNotNull);
    expect(view(app).shouldOffer(now.add(const Duration(days: 8))), isTrue);
  });

  test('older versions and tries for a few are no update', () async {
    feed.releases = [releaseOf('0.0.1'), releaseOf('9.9.9', isPre: true)];
    final app = await start();
    await updates(app).look();
    expect(view(app).release, isNull);
    expect(view(app).problem, isNull);
  });

  test('a failure is told only to who asked', () async {
    feed.problem = UpdateProblem.offline;
    final app = await start();
    await updates(app).allow(true);
    expect(view(app).problem, isNull);
    await updates(app).look();
    expect(view(app).problem, UpdateProblem.offline);
    // The next try by itself waits a few hours.
    await updates(app).lookIfDue();
    expect(feed.asked, 2);
  });

  test('installs exactly the file that was announced', () async {
    final app = await start();
    await updates(app).look();
    await updates(app).install();
    expect(installer.calls, ['check', 'install ${'ab' * 32}']);
    // The user said no to Android, and that is no problem.
    expect(view(app).problem, isNull);
    expect(view(app).phase, UpdatePhase.idle);
    expect(folder.listSync(), isEmpty);
  });

  test('a file that is not right is never handed to Android', () async {
    final app = await start();
    await updates(app).look();
    installer.wrong = 'otherKey';
    await updates(app).install();
    expect(installer.calls, ['check']);
    expect(view(app).problem, UpdateProblem.wrongFile);
    installer.calls.clear();
    download.problem = UpdateProblem.wrongFile;
    await updates(app).install();
    expect(installer.calls, isEmpty);
    expect(folder.listSync(), isEmpty);
  });

  test('nothing is downloaded when the phone does not allow it', () async {
    installer
      ..canInstall = false
      ..allows = false;
    final app = await start();
    await updates(app).look();
    await updates(app).install();
    expect(view(app).problem, UpdateProblem.blocked);
    expect(download.fetched, 0);
    installer.allows = true;
    await updates(app).install();
    expect(download.fetched, 1);
  });

  test('a download can be stopped, and never runs twice', () async {
    final app = await start();
    await updates(app).look();
    download.gate = Completer<void>();
    final work = updates(app).install();
    await pumpEventQueue();
    expect(view(app).phase, UpdatePhase.downloading);
    expect(view(app).part, 0.5);
    await updates(app).install();
    await updates(app).look();
    expect(download.fetched, 1);
    updates(app).stop();
    await work;
    expect(view(app).phase, UpdatePhase.idle);
    expect(installer.calls, isEmpty);
  });

  test('a copy that somebody else built offers nothing', () async {
    installer = FakeInstaller(folder, package: 'org.example.plants');
    final app = await start();
    expect(view(app).isAvailable, isFalse);
    expect(view(app).shouldAsk, isFalse);
    await updates(app).look();
    expect(feed.asked, 0);
  });
}
