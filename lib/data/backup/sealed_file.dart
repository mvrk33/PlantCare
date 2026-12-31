import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// The password is wrong or the file was changed. The two cannot be told apart.
final class CannotOpenException implements Exception {
  const CannotOpenException();
}

/// Not something this app made, or only a part of it.
final class NotABackupException implements Exception {
  const NotABackupException();
}

/// Made by a newer version of the app.
final class NewerBackupException implements Exception {
  const NewerBackupException();
}

/// How much work turning a password into a key takes.
final class PasswordCost {
  const PasswordCost({required this.memoryKib, required this.passes});

  /// A few seconds on a phone.
  static const standard = PasswordCost(memoryKib: 64 * 1024, passes: 3);

  final int memoryKib;
  final int passes;
}

/// An encrypted file that is written and read piece by piece, as photos can be
/// far larger than the memory of a phone.
///
/// Layout: `PLNTCARE`, a version byte, the length of the header as four bytes,
/// the header as JSON, then the pieces. Each is encrypted on its own, with a
/// nonce that holds its number and whether it is the last one. So pieces cannot
/// be changed, swapped, left out, or cut off at the end without notice. The
/// header is authenticated with each of them.
abstract final class SealedFormat {
  static const magic = 'PLNTCARE';
  static const version = 1;
  static const start = 13;
  static const piece = 1024 * 1024;
  static const macLength = 16;

  static final cipher = Xchacha20.poly1305Aead();

  static Uint8List nonce(List<int> prefix, int index, {required bool isLast}) =>
      Uint8List(24)
        ..setAll(0, prefix)
        ..buffer.asByteData().setUint64(16, index << 8 | (isLast ? 1 : 0));

  static Future<SecretKey> keyFrom(
    String password,
    List<int> salt,
    PasswordCost cost,
  ) => Argon2id(
    memory: cost.memoryKib,
    iterations: cost.passes,
    parallelism: 1,
    hashLength: 32,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);

  static Uint8List random(int length) {
    final random = Random.secure();
    return Uint8List.fromList([
      for (var i = 0; i < length; i++) random.nextInt(256),
    ]);
  }
}

class SealedWriter {
  SealedWriter._(this._out, this._key, this._prefix, this._front);

  static Future<SealedWriter> create(
    RandomAccessFile out,
    String password, {
    PasswordCost cost = PasswordCost.standard,
  }) async {
    final salt = SealedFormat.random(16);
    final prefix = SealedFormat.random(16);
    final header = utf8.encode(
      jsonEncode({
        'kdf': 'argon2id',
        'memory': cost.memoryKib,
        'passes': cost.passes,
        'salt': base64Encode(salt),
        'nonce': base64Encode(prefix),
      }),
    );
    final front =
        (BytesBuilder()
              ..add(latin1.encode(SealedFormat.magic))
              ..addByte(SealedFormat.version)
              ..add(
                (ByteData(4)..setUint32(0, header.length)).buffer.asUint8List(),
              )
              ..add(header))
            .takeBytes();
    out.writeFromSync(front);
    return SealedWriter._(
      out,
      await SealedFormat.keyFrom(password, salt, cost),
      prefix,
      front,
    );
  }

  final RandomAccessFile _out;
  final SecretKey _key;
  final Uint8List _prefix;
  final Uint8List _front;
  final _waiting = Uint8List(SealedFormat.piece);
  var _filled = 0;
  var _index = 0;

  Future<void> add(List<int> bytes) async {
    var from = 0;
    while (from < bytes.length) {
      // Written only once more follows, as the last piece is marked.
      if (_filled == _waiting.length) await _write(isLast: false);
      final count = min(bytes.length - from, _waiting.length - _filled);
      _waiting.setRange(_filled, _filled + count, bytes, from);
      _filled += count;
      from += count;
    }
  }

  /// Without this, the file cannot be opened.
  Future<void> close() => _write(isLast: true);

  Future<void> _write({required bool isLast}) async {
    final box = await SealedFormat.cipher.encrypt(
      Uint8List.sublistView(_waiting, 0, _filled),
      secretKey: _key,
      nonce: SealedFormat.nonce(_prefix, _index++, isLast: isLast),
      aad: _front,
    );
    _out
      ..writeFromSync(box.cipherText)
      ..writeFromSync(box.mac.bytes);
    _filled = 0;
  }
}

class SealedReader {
  SealedReader._(this._file, this._key, this._prefix, this._front, this._left);

  /// Reads the first piece, so that a wrong password is noticed at once.
  static Future<SealedReader> open(
    RandomAccessFile file,
    String password,
  ) async {
    final length = file.lengthSync();
    final start = file.readSync(SealedFormat.start);
    if (start.length < SealedFormat.start ||
        latin1.decode(start.sublist(0, 8)) != SealedFormat.magic) {
      throw const NotABackupException();
    }
    if (start[8] > SealedFormat.version) throw const NewerBackupException();
    final size = ByteData.sublistView(start, 9).getUint32(0);
    if (size > 4096 || length < SealedFormat.start + size) {
      throw const NotABackupException();
    }
    final header = file.readSync(size);
    final int memory;
    final int passes;
    final Uint8List salt;
    final Uint8List prefix;
    try {
      final json = jsonDecode(utf8.decode(header)) as Map<String, Object?>;
      if (json['kdf'] != 'argon2id') throw const FormatException();
      memory = json['memory']! as int;
      passes = json['passes']! as int;
      salt = base64Decode(json['salt']! as String);
      prefix = base64Decode(json['nonce']! as String);
      // A made-up file must not be able to use up the phone's memory.
      if (memory < 8 ||
          memory > 256 * 1024 ||
          passes < 1 ||
          passes > 10 ||
          prefix.length != 16) {
        throw const FormatException();
      }
    } on Object {
      throw const NotABackupException();
    }
    final reader = SealedReader._(
      file,
      await SealedFormat.keyFrom(
        password,
        salt,
        PasswordCost(memoryKib: memory, passes: passes),
      ),
      prefix,
      (BytesBuilder()
            ..add(start)
            ..add(header))
          .takeBytes(),
      length - SealedFormat.start - size,
    );
    await reader._next();
    return reader;
  }

  final RandomAccessFile _file;
  final SecretKey _key;
  final Uint8List _prefix;
  final Uint8List _front;

  /// Bytes of the file that were not read yet.
  int _left;
  var _index = 0;
  var _piece = Uint8List(0);
  var _at = 0;

  Future<void> _next() async {
    if (_left < SealedFormat.macLength) throw const NotABackupException();
    final size = min(_left, SealedFormat.piece + SealedFormat.macLength);
    final bytes = _file.readSync(size);
    if (bytes.length != size) throw const NotABackupException();
    _left -= size;
    final end = size - SealedFormat.macLength;
    try {
      _piece = Uint8List.fromList(
        await SealedFormat.cipher.decrypt(
          SecretBox(
            Uint8List.sublistView(bytes, 0, end),
            nonce: SealedFormat.nonce(_prefix, _index++, isLast: _left == 0),
            mac: Mac(Uint8List.sublistView(bytes, end)),
          ),
          secretKey: _key,
          aad: _front,
        ),
      );
    } on SecretBoxAuthenticationError {
      throw const CannotOpenException();
    }
    _at = 0;
  }

  /// Up to [most] bytes, and none only at the very end.
  Future<Uint8List> some(int most) async {
    while (_at == _piece.length) {
      if (_left == 0) return Uint8List(0);
      await _next();
    }
    final count = min(most, _piece.length - _at);
    final part = Uint8List.sublistView(_piece, _at, _at + count);
    _at += count;
    return part;
  }

  /// Exactly [count] bytes.
  Future<Uint8List> exactly(int count) async {
    final all = BytesBuilder();
    while (all.length < count) {
      final part = await some(count - all.length);
      if (part.isEmpty) throw const NotABackupException();
      all.add(part);
    }
    return all.takeBytes();
  }
}
