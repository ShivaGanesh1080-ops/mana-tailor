import 'package:flutter/services.dart';

/// Hands a file to another app and takes one from the person.
abstract interface class FileExchange {
  /// Opens Android's share sheet. False when nothing could be opened.
  Future<bool> share(String path);

  /// Path of a private copy of the chosen file, or null if the person went
  /// back.
  Future<String?> pick();
}

/// Talks to FileBridge.kt.
class AndroidFiles implements FileExchange {
  static const _channel = MethodChannel('mana_tailor/files');

  @override
  Future<bool> share(String path) async =>
      await _channel.invokeMethod<bool>('share', {'path': path}) ?? false;

  @override
  Future<String?> pick() => _channel.invokeMethod<String>('pick');
}
