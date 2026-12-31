import 'package:flutter/services.dart';

/// Hands files to other places on the phone, and takes them from there. The
/// user picks the place each time, so no permission is needed.
abstract interface class PhoneFiles {
  /// False if the user went back.
  Future<bool> save(String path, {required String name, required String type});

  /// The path of a copy, or null if the user went back.
  Future<String?> open();
}

class PlatformPhoneFiles implements PhoneFiles {
  const PlatformPhoneFiles();

  static const _channel = MethodChannel('plantcare/files');

  @override
  Future<bool> save(
    String path, {
    required String name,
    required String type,
  }) async =>
      await _channel.invokeMethod<bool>('save', {
        'path': path,
        'name': name,
        'type': type,
      }) ??
      false;

  @override
  Future<String?> open() => _channel.invokeMethod<String>('open');
}
