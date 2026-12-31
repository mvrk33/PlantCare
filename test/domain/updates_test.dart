import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/about.dart';
import 'package:plantcare/domain/updates.dart';

import '../data/updates/fake_github.dart';

void main() {
  AppVersion version(String text) => AppVersion.tryParse(text)!;

  final github = UpdateSource.of(package: appPackage)!;

  group('versions', () {
    test('are in the right order', () {
      const inOrder = [
        '0.9.9',
        '1.0.0-1',
        '1.0.0-2',
        '1.0.0-10',
        '1.0.0-alpha',
        '1.0.0-alpha.1',
        '1.0.0-alpha.beta',
        '1.0.0-beta.2',
        '1.0.0-beta.11',
        '1.0.0-rc.1',
        '1.0.0',
        '1.0.1',
        '1.9.0',
        '1.10.0',
        '2.0.0-beta',
        '2.0.0',
        '10.0.0',
      ];
      for (var a = 0; a < inOrder.length; a++) {
        for (var b = 0; b < inOrder.length; b++) {
          expect(
            version(inOrder[a]).compareTo(version(inOrder[b])).sign,
            a.compareTo(b),
            reason: '${inOrder[a]} and ${inOrder[b]}',
          );
        }
      }
    });

    test('are written as they were read', () {
      for (final text in ['1.2.0', '1.2.0-beta.1']) {
        expect('${version(text)}', text);
        expect(version(text), version(text));
      }
    });

    test('must look like one', () {
      for (final odd in [
        '',
        '1',
        '1.2',
        '1.2.3.4',
        '01.2.3',
        '1.2.3-',
        '1.2.3-a..b',
        '1.2.3-../../x',
        '1.2.3+4',
        ' 1.2.3',
        '1.2.3\n',
        '-1.2.3',
        '1.2.9999999',
        '١.٢.٣',
      ]) {
        expect(AppVersion.tryParse(odd), isNull, reason: odd);
      }
    });
  });

  group('the source', () {
    UpdateSource? source({String package = appPackage, String given = ''}) =>
        UpdateSource.of(package: package, given: given);

    test('is GitHub for the real app, whatever was given', () {
      for (final given in ['', 'https://example.com/feed']) {
        final found = source(given: given)!;
        expect(found.lists.map((list) => '$list'), [
          'https://github.com/mvrk33/PlantCare/releases/download/updates/updates.json',
          'https://api.github.com/repos/mvrk33/PlantCare/releases?per_page=10',
        ]);
        expect(found.lists.every(found.allows), isTrue);
        expect(found.isTest, isFalse);
      }
    });

    test('is nowhere for the copy for checks, unless one was given', () {
      UpdateSource? check(String given) =>
          source(package: '$appPackage.check', given: given);
      expect(check(''), isNull);
      final found = check('http://10.0.2.2:8000/feed')!;
      expect(found.isTest, isTrue);
      expect('${found.lists.single}', 'http://10.0.2.2:8000/feed');
      expect(check('https://example.com/feed'), isNotNull);
      for (final odd in ['http://example.com/feed', 'file:///x', 'x', '::']) {
        expect(check(odd), isNull, reason: odd);
      }
    });

    test('is nowhere for a copy that somebody else built', () {
      expect(
        source(package: 'org.example.budget', given: 'https://example.com'),
        isNull,
      );
    });

    test('allows only GitHub, and only over https', () {
      for (final good in [
        'https://api.github.com/x',
        'https://github.com/x',
        'https://GitHub.com/x',
        'https://objects.githubusercontent.com/x',
        'https://release-assets.githubusercontent.com:443/x?y=z',
      ]) {
        expect(github.allows(Uri.parse(good)), isTrue, reason: good);
      }
      for (final bad in [
        'http://github.com/x',
        'https://github.com:8443/x',
        'https://github.com.example.com/x',
        'https://example.com/github.com',
        'https://notgithub.com/x',
        'https://gist.github.com/x',
        'https://githubusercontent.com/x',
        'https://evilgithubusercontent.com/x',
        'https://github.com@example.com/x',
        'https://user@github.com/x',
        'https://10.0.2.2/x',
        'http://10.0.2.2/x',
        'ftp://github.com/x',
        '/x',
      ]) {
        expect(github.allows(Uri.parse(bad)), isFalse, reason: bad);
      }
    });

    test('allows plain http only to the computer of an emulator', () {
      final test = source(
        package: '$appPackage.check',
        given: 'http://10.0.2.2:8000/feed',
      )!;
      expect(test.allows(Uri.parse('http://10.0.2.2:9000/x')), isTrue);
      expect(test.allows(Uri.parse('https://example.com/x')), isTrue);
      expect(test.allows(Uri.parse('http://example.com/x')), isFalse);
      expect(test.allows(Uri.parse('http://10.0.2.20/x')), isFalse);
    });
  });

  group('the newest update', () {
    NewestUpdate newest(
      Object? releases, {
      String running = '1.1.0',
      List<String> abis = const ['arm64-v8a', 'armeabi-v7a'],
    }) => newestUpdate(
      releases,
      running: version(running),
      abis: abis,
      source: github,
    );

    String? found(Object? releases) => newest(releases).release?.file.name;

    test('is the highest version, wherever it stands', () {
      final releases = [
        releaseJson('1.9.0'),
        releaseJson('1.10.0'),
        releaseJson('1.2.0'),
      ];
      final release = newest(releases).release!;
      expect('${release.version}', '1.10.0');
      expect(release.notes, '## New in 1.10.0\n- One thing');
      expect(release.file.size, 3);
      expect(
        release.pageUrl,
        'https://github.com/mvrk33/PlantCare/releases/tag/v1.10.0',
      );
    });

    test('is never the same or an older one', () {
      for (final other in ['1.1.0', '1.0.9', '1.1.0-beta', '0.9.0']) {
        final result = newest([releaseJson(other)]);
        expect(result, (release: null, passedOver: null), reason: other);
      }
      expect(newest(const <Object?>[]).release, isNull);
    });

    test('is never a draft', () {
      expect(
        found([releaseJson('1.2.0', change: (r) => r['draft'] = true)]),
        isNull,
      );
    });

    test('has the file for the first kind of phone there is one for', () {
      final all = [releaseJson('1.2.0')];
      expect(found(all), 'plantcare-arm64-1.2.0.apk');
      expect(
        newest(all, abis: ['armeabi-v7a', 'armeabi']).release!.file.name,
        'plantcare-arm32-1.2.0.apk',
      );
      expect(
        newest(all, abis: ['x86_64', 'arm64-v8a']).release!.file.name,
        'plantcare-x86_64-1.2.0.apk',
      );
      expect(
        found([
          releaseJson('1.2.0', kinds: ['arm32']),
        ]),
        'plantcare-arm32-1.2.0.apk',
      );
    });

    test('is never a pre-release', () {
      final trial = releaseJson(
        '1.3.0',
        change: (release) => release['prerelease'] = true,
      );
      expect(newest([trial]), (release: null, passedOver: null));
      final result = newest([trial, releaseJson('1.2.0')]);
      expect('${result.release!.version}', '1.2.0');
    });

    test('says when there is none for this phone', () {
      final releases = [
        releaseJson('1.3.0', kinds: ['arm64']),
        releaseJson('1.2.0', kinds: ['arm64']),
      ];
      final result = newest(releases, abis: ['armeabi-v7a']);
      expect(result.release, isNull);
      expect(result.passedOver, version('1.3.0'));
      expect(newest(releases, abis: const []).release, isNull);
    });

    test('is the one before when the latest has no sound file', () {
      final result = newest([
        releaseJson('1.3.0', kinds: const []),
        releaseJson('1.2.0'),
      ]);
      expect('${result.release!.version}', '1.2.0');
      expect(result.passedOver, isNull);
    });

    test('needs a checksum, a size and an address that make sense', () {
      final odd = <String, List<Object?>>{
        'digest': [
          null,
          '',
          5,
          'sha256:',
          'sha256:abc',
          'md5:${'a' * 64}',
          'sha256:${'g' * 64}',
          'sha256:${'a' * 65}',
        ],
        'size': [null, 0, -1, '3', 3.5, largestUpdate + 1],
        'browser_download_url': [
          null,
          5,
          '',
          '::',
          'http://github.com/x.apk',
          'https://example.com/x.apk',
          'file:///x.apk',
        ],
      };
      for (final MapEntry(:key, :value) in odd.entries) {
        for (final bad in value) {
          final result = newest([
            releaseJson('1.2.0', changeAsset: (asset) => asset[key] = bad),
          ]);
          expect(result.release, isNull, reason: '$key: $bad');
          expect(result.passedOver, version('1.2.0'), reason: '$key: $bad');
        }
      }
    });

    test('does not stumble over odd parts of the answer', () {
      final releases = [
        null,
        5,
        'x',
        const <Object?>[],
        const <String, Object?>{},
        for (final tag in [null, 7, '', 'v', '1.9.0', 'v1.9', 'v../..'])
          releaseJson('1.9.0', change: (r) => r['tag_name'] = tag),
        for (final assets in [
          null,
          'x',
          const {'a': 1},
          [null, 3, <Object?>[], <String, Object?>{}],
        ])
          releaseJson('1.9.0', change: (r) => r['assets'] = assets),
        releaseJson('1.2.0', change: (r) => r['body'] = 12),
      ];
      final release = newest(releases).release!;
      expect('${release.version}', '1.2.0');
      expect(release.notes, '');
    });

    test('refuses an answer that is no list', () {
      for (final odd in [null, 'x', 1, const <String, Object?>{}]) {
        expect(() => newest(odd), throwsFormatException);
      }
    });

    test('has notes of a length that a page can show', () {
      final release = newest([
        releaseJson('1.2.0', change: (r) => r['body'] = '🪔' * 300000),
      ]).release!;
      expect(release.notes.length, lessThan(21000));
      expect(release.notes, endsWith('🪔…'));
    });

    test('is checked again when it is read back', () {
      final stored = newest([releaseJson('1.2.0')]).release!.toStored();
      final again = newest([stored]).release!;
      expect('${again.version}', '1.2.0');
      expect(again.file.sha256, sha256Of([1, 2, 3]));
      // After the update it is no longer newer.
      expect(newest([stored], running: '1.2.0').release, isNull);
    });
  });

  group('what the phone remembers', () {
    final noon = DateTime(2027, 1, 20, 12);

    test('nothing is asked before a yes', () {
      expect(const UpdateMemory().mayLook(noon), isFalse);
      expect(const UpdateMemory(isAllowed: false).mayLook(noon), isFalse);
      expect(const UpdateMemory().allow(true).mayLook(noon), isTrue);
    });

    test('once a day, and sooner after a failure', () {
      final yes = const UpdateMemory(isAllowed: true);
      final looked = yes.answered(noon, null);
      expect(looked.mayLook(noon.add(const Duration(hours: 23))), isFalse);
      expect(looked.mayLook(noon.add(const Duration(hours: 24))), isTrue);
      final failed = yes.tried(noon);
      expect(failed.mayLook(noon.add(const Duration(hours: 3))), isFalse);
      expect(failed.mayLook(noon.add(const Duration(hours: 4))), isTrue);
      // The clock was wrong before.
      expect(looked.mayLook(noon.subtract(const Duration(days: 9))), isTrue);
    });

    test('"Not now" lasts a week, for that version only', () {
      final memory = const UpdateMemory().notNow(version('0.4.0'), noon);
      bool may(String v, int days) =>
          memory.mayOffer(version(v), noon.add(Duration(days: days)));
      expect(may('0.4.0', 6), isFalse);
      expect(may('0.4.0', 7), isTrue);
      expect(may('0.4.1', 0), isTrue);
    });

    test('is the same after a restart, whatever is in there', () {
      final memory = const UpdateMemory(isAllowed: true)
          .notNow(version('0.4.0'), noon)
          .tried(noon);
      final read = UpdateMemory.fromStored(memory.toStored());
      expect(read.toStored(), memory.toStored());
      for (final odd in [
        null,
        5,
        'x',
        <Object?>[],
        {'allowed': 'yes', 'lookedAt': -1, 'later': 7},
        {'triedAt': 1 << 62},
      ]) {
        final memory = UpdateMemory.fromStored(odd);
        expect(
          (memory.isAllowed, memory.lookedAt, memory.later),
          (null, null, null),
        );
      }
    });
  });

  test('notes are plain words', () {
    expect(
      plainNotes('## New\n- **Backup** of `all`\n* [docs](https://x.y/z)'),
      'New\n• Backup of all\n• docs',
    );
  });

  test('the version is the same as in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\nversion: $appVersion+'));
  });

  test('every code of the phone has a meaning', () {
    expect(problemOfCode('storage'), UpdateProblem.noRoom);
    expect(problemOfCode('otherKey'), UpdateProblem.wrongFile);
    expect(problemOfCode('busy'), UpdateProblem.stillInstalling);
    expect(problemOfCode('something new'), UpdateProblem.unexpected);
  });
}
