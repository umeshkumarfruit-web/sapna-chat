import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Phone browsers cannot share a screen.
final canShareScreenProvider = Provider<bool>(
  (ref) => kIsWeb
      ? defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS
      : defaultTargetPlatform == TargetPlatform.android,
);

/// The picture of this device's screen, until it is stopped here or by the
/// system.
class ScreenCapture {
  ScreenCapture._(this._stream);

  static const _channel = MethodChannel('screen_share');

  final MediaStream _stream;
  bool _isStopped = false;

  MediaStreamTrack get track => _stream.getVideoTracks().first;

  /// Null when the person decides against it.
  static Future<ScreenCapture?> start(VoidCallback onEnded) async {
    if (!kIsWeb) {
      final isAllowed = await Helper.requestCapturePermission(
        fullScreenOnly: true,
      );
      if (!isAllowed) return null;
      // Android wants the notification after the permission, before the picture.
      await _channel.invokeMethod<void>('start');
    }
    try {
      final stream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': false,
      });
      final capture = ScreenCapture._(stream);
      void ended() {
        if (!capture._isStopped) onEnded();
      }

      capture.track.onEnded = ended;
      if (!kIsWeb) {
        _channel.setMethodCallHandler((call) async {
          if (call.method == 'ended') ended();
        });
      }
      return capture;
    } on Object catch (error) {
      await _hideNotification();
      // Browsers report a closed dialog like this.
      if (kIsWeb && '$error'.contains('NotAllowed')) return null;
      rethrow;
    }
  }

  Future<void> stop() async {
    if (_isStopped) return;
    _isStopped = true;
    try {
      for (final track in _stream.getTracks()) {
        await track.stop();
      }
      await _stream.dispose();
    } finally {
      await _hideNotification();
    }
  }

  static Future<void> _hideNotification() async {
    if (!kIsWeb) await _channel.invokeMethod<void>('stop');
  }
}
