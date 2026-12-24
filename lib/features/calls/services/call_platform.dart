import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Puts the app behind the lock screen. True if the phone is locked.
final hideBehindLockProvider = Provider<Future<bool> Function()>(
  (ref) => CallPlatform.hideBehindLock,
);

/// What a call needs from Android itself. Does nothing elsewhere.
abstract final class CallPlatform {
  static const _channel = MethodChannel('calls');

  /// Keeps the microphone working while the screen is off or another app is
  /// open. Android shows a notification meanwhile.
  static Future<void> begin() => _invoke('begin');
  static Future<void> end() => _invoke('end');

  static Future<bool> hideBehindLock() async =>
      await _invoke('hideBehindLock') == true;

  static Future<Object?> _invoke(String method) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on Exception catch (error) {
      debugPrint('$method not done: ${error.runtimeType}');
      return null;
    }
  }
}
