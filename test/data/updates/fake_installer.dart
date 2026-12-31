import 'dart:io';

import 'package:plantcare/data/updates/installer.dart';

class FakeInstaller implements UpdateInstaller {
  FakeInstaller(this.folder, {this.package = 'io.github.mvrk33.plantcare'});

  final Directory folder;
  final String package;
  bool canInstall = true;

  /// What the user answers in the settings of the phone.
  bool allows = true;
  String? wrong;
  String code = 'cancelled';
  final calls = <String>[];

  @override
  Future<UpdatePhone> info() async => UpdatePhone(
    abis: const ['arm64-v8a', 'armeabi-v7a'],
    installer: null,
    package: package,
    versionCode: 2003,
    folder: folder.path,
    canInstall: canInstall,
  );

  @override
  Future<bool> allow() async {
    calls.add('allow');
    return canInstall = allows;
  }

  @override
  Future<String?> check(String path) async {
    calls.add('check');
    return wrong;
  }

  @override
  Future<String> install(String path, {required String sha256}) async {
    calls.add('install $sha256');
    return code;
  }
}

/// A release as GitHub lists it.
Map<String, Object?> releaseOf(String version, {bool isPre = false}) => {
  'tag_name': 'v$version',
  'draft': false,
  'prerelease': isPre,
  'body': '- **Good** news',
  'assets': [
    {
      'name': 'plantcare-arm64-$version.apk',
      'size': 20000000,
      'digest': 'sha256:${'ab' * 32}',
      'browser_download_url':
          'https://github.com/mvrk33/PlantCare/releases/download/v$version/plantcare-arm64-$version.apk',
    },
  ],
};
