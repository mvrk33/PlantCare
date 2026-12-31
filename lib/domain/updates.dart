/// Which update is offered, when to look for one, and from where. No network in
/// here.
library;

import 'about.dart';

/// The name of the real app at Android. The copy for checks ends in `.check`.
const appPackage = 'io.github.mvrk33.plantcare';

/// The list that every release brings up to date, see docs/release.md. It lies
/// where the updates themselves do: a phone that cannot reach it could not
/// download one either.
const _list = '$sourceUrl/releases/download/updates/updates.json';

/// The same from GitHub itself, for when the list cannot be had. It answers only
/// 60 questions an hour from one internet address, which many phones in a mobile
/// network can share.
const _releases =
    'https://api.github.com/repos/mvrk33/PlantCare/releases?per_page=10';

/// Far more than the app has ever needed.
const largestUpdate = 100 * 1024 * 1024;

/// How often the app looks by itself, and how soon again after that failed.
const lookEvery = Duration(hours: 24);
const tryAgainAfter = Duration(hours: 4);

/// How long "Not now" lasts.
const notNowFor = Duration(days: 7);

/// The kinds of phones there is a file for, by their name at Android.
const _filesFor = {
  'arm64-v8a': 'arm64',
  'armeabi-v7a': 'arm32',
  'x86_64': 'x86_64',
};

/// What can go wrong. The words for it are chosen by the page.
enum UpdateProblem {
  /// No connection, or it broke off.
  offline,

  /// GitHub answers only so many questions an hour from one address.
  tooOften,

  /// GitHub has a problem, or its answer makes no sense or leads elsewhere.
  unexpected,

  /// The file is damaged, or not from PlantCare. It was deleted.
  wrongFile,

  /// The phone is full.
  noRoom,

  /// The phone, or whoever manages it, does not allow it.
  blocked,

  /// It does not go together with what is installed.
  conflict,

  /// It is not made for this phone.
  incompatible,

  /// Android is still busy with an earlier try.
  stillInstalling,
}

/// The codes of the channel in words of this app. "cancelled" is not among
/// them, because nothing is wrong then.
UpdateProblem problemOfCode(String code) => switch (code) {
  'unreadable' ||
  'otherApp' ||
  'otherKey' ||
  'invalid' ||
  'wrongFile' => UpdateProblem.wrongFile,
  'notNewer' || 'incompatible' => UpdateProblem.incompatible,
  'blocked' => UpdateProblem.blocked,
  'conflict' => UpdateProblem.conflict,
  'storage' => UpdateProblem.noRoom,
  'busy' => UpdateProblem.stillInstalling,
  _ => UpdateProblem.unexpected,
};

/// A version such as 1.2.0 or 1.2.0-beta.1, in the order of semver.org.
final class AppVersion implements Comparable<AppVersion> {
  const AppVersion._(this._numbers, this._suffix);

  static final _shape = RegExp(
    r'^(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})'
    r'(?:-([0-9A-Za-z-]{1,20}(?:\.[0-9A-Za-z-]{1,20}){0,4}))?$',
  );

  static AppVersion? tryParse(String text) {
    final match = _shape.firstMatch(text);
    if (match == null) return null;
    return AppVersion._([
      for (var i = 1; i <= 3; i++) int.parse(match[i]!),
    ], match[4]?.split('.') ?? const []);
  }

  final List<int> _numbers;
  final List<String> _suffix;

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  int compareTo(AppVersion other) {
    for (var i = 0; i < 3; i++) {
      final order = _numbers[i].compareTo(other._numbers[i]);
      if (order != 0) return order;
    }
    // 1.2.0-beta comes before 1.2.0.
    if (_suffix.isEmpty || other._suffix.isEmpty) {
      return other._suffix.length.sign - _suffix.length.sign;
    }
    for (var i = 0; i < _suffix.length && i < other._suffix.length; i++) {
      final order = _comparePart(_suffix[i], other._suffix[i]);
      if (order != 0) return order;
    }
    return _suffix.length.compareTo(other._suffix.length);
  }

  static final _digits = RegExp(r'^\d+$');

  /// Numbers by their value, and before words.
  static int _comparePart(String a, String b) =>
      switch ((_digits.hasMatch(a), _digits.hasMatch(b))) {
        (true, true) => BigInt.parse(a).compareTo(BigInt.parse(b)),
        (true, false) => -1,
        (false, true) => 1,
        (false, false) => a.compareTo(b),
      };

  @override
  bool operator ==(Object other) =>
      other is AppVersion && '$other' == toString();

  @override
  int get hashCode => toString().hashCode;

  @override
  String toString() =>
      '${_numbers.join('.')}${_suffix.isEmpty ? '' : '-${_suffix.join('.')}'}';
}

/// Where updates come from, and which addresses may be asked on the way.
final class UpdateSource {
  const UpdateSource._(this.lists, {required this.isTest});

  /// Null when this copy of the app does not look for updates, as one that
  /// somebody else built is not ours to replace.
  ///
  /// [given] is an address that was chosen when the app was built. It only
  /// counts in the copy for checks, which looks for nothing without it.
  static UpdateSource? of({required String package, String given = ''}) {
    if (package == appPackage) {
      return UpdateSource._([
        Uri.parse(_list),
        Uri.parse(_releases),
      ], isTest: false);
    }
    if (package != '$appPackage.check') return null;
    final url = Uri.tryParse(given);
    if (url == null) return null;
    final source = UpdateSource._([url], isTest: true);
    return source.allows(url) ? source : null;
  }

  /// Where the versions are listed, all in the shape of GitHub's answer. The next
  /// one is asked only when the one before gave no list.
  final List<Uri> lists;

  /// Whether updates are only being tried out.
  final bool isTest;

  /// Asked before every connection, also after GitHub has sent the app on.
  bool allows(Uri address) {
    if (address.host.isEmpty || address.userInfo.isNotEmpty) return false;
    if (isTest) {
      // The computer that an emulator runs on.
      return address.isScheme('https') ||
          (address.isScheme('http') && address.host == '10.0.2.2');
    }
    return address.isScheme('https') &&
        address.port == 443 &&
        (address.host == 'api.github.com' ||
            address.host == 'github.com' ||
            address.host.endsWith('.githubusercontent.com'));
  }
}

/// Where everybody can read about [version] on the web.
String releasePage(AppVersion version) => '$sourceUrl/releases/tag/v$version';

/// The file of a release that fits this phone.
final class UpdateFile {
  const UpdateFile({
    required this.name,
    required this.size,
    required this.sha256,
    required this.url,
  });

  final String name;
  final int size;

  /// In small hexadecimal letters.
  final String sha256;
  final Uri url;
}

final class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.notes,
    required this.file,
  });

  final AppVersion version;

  /// What is new, in Markdown. It comes from outside: show it as plain text and
  /// open none of its links by themselves.
  final String notes;
  final UpdateFile file;

  /// The same on the web.
  String get pageUrl => releasePage(version);

  /// In the shape of GitHub's answer, so that [newestUpdate] checks it again
  /// when it is read back.
  Map<String, Object?> toStored() => {
    'tag_name': 'v$version',
    'body': notes,
    'assets': [
      {
        'name': file.name,
        'size': file.size,
        'digest': 'sha256:${file.sha256}',
        'browser_download_url': '${file.url}',
      },
    ],
  };
}

/// [passedOver] is a newer version without a sound file for this phone. It is
/// null when there is something to offer.
typedef NewestUpdate = ({UpdateRelease? release, AppVersion? passedOver});

/// The highest version above [running] that this phone can use. [releases] is
/// GitHub's answer, of which nothing is taken for granted. What is odd in it is
/// left out, and so is a pre-release: it is only for those who fetch it. Throws a [FormatException] when it is no list at all.
NewestUpdate newestUpdate(
  Object? releases, {
  required AppVersion running,
  required List<String> abis,
  required UpdateSource source,
}) {
  if (releases is! List) throw const FormatException();
  UpdateRelease? best;
  AppVersion? passedOver;
  for (final release in releases) {
    if (release is! Map || release['draft'] == true) continue;
    if (release['prerelease'] == true) continue;
    final tag = release['tag_name'];
    if (tag is! String || !tag.startsWith('v')) continue;
    final version = AppVersion.tryParse(tag.substring(1));
    if (version == null || !(version > running)) continue;
    final file = _fileFor(abis, version, release['assets'], source);
    if (file == null) {
      if (passedOver == null || version > passedOver) passedOver = version;
    } else if (best == null || version > best.version) {
      best = UpdateRelease(
        version: version,
        notes: _notes(release['body']),
        file: file,
      );
    }
  }
  return (release: best, passedOver: best == null ? passedOver : null);
}

/// Of the first kind that there is a file for. When something is wrong with that
/// one, no other is taken in its place.
UpdateFile? _fileFor(
  List<String> abis,
  AppVersion version,
  Object? assets,
  UpdateSource source,
) {
  if (assets is! List) return null;
  for (final abi in abis) {
    final kind = _filesFor[abi];
    if (kind == null) continue;
    final name = 'plantcare-$kind-$version.apk';
    for (final asset in assets) {
      if (asset is Map && asset['name'] == name) {
        return _file(name, asset, source);
      }
    }
  }
  return null;
}

final _digest = RegExp(r'^sha256:([0-9a-f]{64})$');

UpdateFile? _file(String name, Map<Object?, Object?> asset, UpdateSource from) {
  final size = asset['size'];
  final digest = asset['digest'];
  final address = asset['browser_download_url'];
  if (size is! int || size <= 0 || size > largestUpdate) return null;
  if (digest is! String || address is! String) return null;
  final sha256 = _digest.firstMatch(digest.toLowerCase())?[1];
  final url = Uri.tryParse(address);
  if (sha256 == null || url == null || !from.allows(url)) return null;
  return UpdateFile(name: name, size: size, sha256: sha256, url: url);
}

const _longestNotes = 10000;

String _notes(Object? body) {
  if (body is! String) return '';
  final text = body.replaceAll('\r\n', '\n').trim();
  return text.length <= _longestNotes
      ? text
      : '${String.fromCharCodes(text.runes.take(_longestNotes))}…';
}

/// What this phone remembers about updates. It means nothing on another one.
final class UpdateMemory {
  const UpdateMemory({
    this.isAllowed,
    this.lookedAt,
    this.triedAt,
    this.later,
    this.laterAt,
    this.found,
  });

  /// Never fails. What cannot be read is as if it had never been.
  factory UpdateMemory.fromStored(Object? stored) {
    if (stored is! Map) return const UpdateMemory();
    DateTime? time(String key) {
      final value = stored[key];
      // More than this is no date, and would throw.
      return value is int && value >= 0 && value <= 8640000000000000
          ? DateTime.fromMillisecondsSinceEpoch(value)
          : null;
    }

    final allowed = stored['allowed'];
    final later = stored['later'];
    return UpdateMemory(
      isAllowed: allowed is bool ? allowed : null,
      lookedAt: time('lookedAt'),
      triedAt: time('triedAt'),
      later: later is String ? AppVersion.tryParse(later) : null,
      laterAt: time('laterAt'),
      found: stored['found'],
    );
  }

  /// Whether the app may look by itself. Null until the user was asked.
  final bool? isAllowed;

  /// When the app last got an answer.
  final DateTime? lookedAt;

  /// When it last tried to, whether that worked or not.
  final DateTime? triedAt;

  /// "Not now", and when that was.
  final AppVersion? later;
  final DateTime? laterAt;

  /// The release that was found last, for [newestUpdate], so that it is still
  /// there after a restart without asking again.
  final Object? found;

  Map<String, Object?> toStored() => {
    'allowed': isAllowed,
    'lookedAt': lookedAt?.millisecondsSinceEpoch,
    'triedAt': triedAt?.millisecondsSinceEpoch,
    'later': later?.toString(),
    'laterAt': laterAt?.millisecondsSinceEpoch,
    'found': found,
  };

  /// Whether it is time to look by itself. A clock that was set back does not
  /// stop that.
  bool mayLook(DateTime now) {
    if (isAllowed != true) return false;
    bool isOver(DateTime? since, Duration wait) =>
        since == null || since.isAfter(now) || now.difference(since) >= wait;
    return isOver(lookedAt, lookEvery) && isOver(triedAt, tryAgainAfter);
  }

  /// Whether to speak of [version] without being asked.
  bool mayOffer(AppVersion version, DateTime now) =>
      version != later ||
      laterAt == null ||
      laterAt!.isAfter(now) ||
      now.difference(laterAt!) >= notNowFor;

  UpdateMemory allow(bool isAllowed) => _with(isAllowed: isAllowed);
  UpdateMemory tried(DateTime at) => _with(triedAt: at);
  UpdateMemory notNow(AppVersion version, DateTime at) =>
      _with(later: version, laterAt: at);
  UpdateMemory answered(DateTime at, UpdateRelease? release) => UpdateMemory(
    isAllowed: isAllowed,
    lookedAt: at,
    triedAt: at,
    later: later,
    laterAt: laterAt,
    found: release?.toStored(),
  );

  UpdateMemory _with({
    bool? isAllowed,
    DateTime? triedAt,
    AppVersion? later,
    DateTime? laterAt,
  }) => UpdateMemory(
    isAllowed: isAllowed ?? this.isAllowed,
    lookedAt: lookedAt,
    triedAt: triedAt ?? this.triedAt,
    later: later ?? this.later,
    laterAt: laterAt ?? this.laterAt,
    found: found,
  );
}

/// Notes without the signs of Markdown, as they are shown as plain words.
String plainNotes(String notes) => notes
    .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (match) => match[1]!)
    .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
    .replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '• ')
    .replaceAll(RegExp(r'\*\*|`'), '')
    .trim();
