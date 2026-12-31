import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps the layers of docs/ARCHITECTURE.md apart.
void main() {
  final files = [
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart')) file,
  ];
  String pathOf(File file) => file.path.replaceAll(r'\', '/');

  final imports = <({String file, String target})>[
    for (final file in files)
      for (final match in RegExp(
        r'''^(?:import|export) '([^']+)'''
        "'",
        multiLine: true,
      ).allMatches(file.readAsStringSync()))
        (
          file: pathOf(file),
          target: match[1]!.startsWith('package:plantcare/')
              ? match[1]!.replaceFirst('package:plantcare/', 'lib/')
              : match[1]!.startsWith(RegExp('package:|dart:'))
              ? match[1]!
              : Uri.parse(pathOf(file)).resolve(match[1]!).path,
        ),
  ];

  /// What each layer may use of the others.
  const allowed = {
    'domain': <String>{},
    'data': {'domain'},
    'state': {'domain', 'data'},
    'ui': {'domain'},
    'features': {'domain', 'state', 'ui'},
    'app': {'domain', 'data', 'state', 'ui', 'features'},
  };

  test('there is something to check', () => expect(imports, isNotEmpty));

  test('layers only use what they may', () {
    String? layer(String path) =>
        RegExp('^lib/([^/]+)/').firstMatch(path)?.group(1);
    expect([
      for (final i in imports)
        if ((layer(i.file), layer(i.target)) case (final from?, final to?)
            when from != to && !(allowed[from]?.contains(to) ?? false))
          '${i.file} imports ${i.target}',
    ], isEmpty);
  });

  test('the planner needs nothing but Dart, and never reads the clock', () {
    final domain = files.where((f) => pathOf(f).startsWith('lib/domain/'));
    expect(domain, isNotEmpty);
    for (final file in domain) {
      expect(file.readAsStringSync(), isNot(contains('DateTime.now')));
    }
    expect([
      for (final i in imports)
        if (i.file.startsWith('lib/domain/') &&
            !i.target.startsWith('lib/domain/') &&
            !i.target.startsWith('dart:math'))
          '${i.file} imports ${i.target}',
    ], isEmpty);
  });

  test('features never import each other', () {
    String? feature(String path) =>
        RegExp('^lib/features/([^/]+)/').firstMatch(path)?.group(1);
    expect([
      for (final i in imports)
        if ((feature(i.file), feature(i.target)) case (final a?, final b?)
            when a != b)
          '${i.file} imports ${i.target}',
    ], isEmpty);
  });

  test('network calls stay in the updater and optional cloud services', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml');
    final text = manifest.readAsStringSync();
    expect(
      RegExp('android.permission.([A-Z_]+)').allMatches(text).map((m) => m[1]),
      [
        'INTERNET',
        'REQUEST_INSTALL_PACKAGES',
        'POST_NOTIFICATIONS',
        'RECEIVE_BOOT_COMPLETED',
      ],
    );
    expect(text, contains('android:allowBackup="false"'));
    final network = RegExp(
      r'\b(HttpClient|WebSocket|RawSocket|SecureSocket|Socket|NetworkImage)\b|Image\.network',
    );
    expect([
      for (final file in files)
        if (!pathOf(file).startsWith('lib/data/updates/') &&
            !pathOf(file).startsWith('lib/data/cloud/') &&
            network.hasMatch(file.readAsStringSync()))
          pathOf(file),
    ], isEmpty);
  });
}
