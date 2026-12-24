import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

final callRingerProvider = Provider<CallRinger>((ref) {
  final ringer = CallRinger();
  ref.onDispose(ringer.stop);
  return ringer;
});

/// Rings for an incoming call, and lets the caller hear that it rings.
class CallRinger {
  AudioPlayer? _player;
  Timer? _buzz;

  void incoming() {
    // Follows the ringtone volume of the phone, not that of music.
    final player = AudioPlayer(
      handleInterruptions: false,
      androidApplyAudioAttributes: false,
    );
    _play(
      'assets/sounds/ringtone.wav',
      player,
      prepare: () => player.setAndroidAudioAttributes(
        const AndroidAudioAttributes(
          usage: AndroidAudioUsage.notificationRingtone,
          contentType: AndroidAudioContentType.sonification,
        ),
      ),
    );
    unawaited(HapticFeedback.vibrate());
    _buzz = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(HapticFeedback.vibrate()),
    );
  }

  /// The call already holds the sound of the phone. Asking for it again would
  /// make the two silence each other.
  void outgoing() => _play(
    'assets/sounds/ringback.wav',
    AudioPlayer(handleInterruptions: false, androidApplyAudioAttributes: false),
  );

  void _play(
    String asset,
    AudioPlayer player, {
    Future<void> Function()? prepare,
  }) {
    stop();
    _player = player;
    unawaited(() async {
      try {
        await prepare?.call();
        await player.setAsset(asset);
        await player.setLoopMode(LoopMode.one);
        if (identical(_player, player)) await player.play();
      } on Object {
        // Browsers stay silent until the page was touched. The screen shows it.
      }
    }());
  }

  void stop() {
    _buzz?.cancel();
    _buzz = null;
    final player = _player;
    _player = null;
    if (player != null) unawaited(player.dispose());
  }
}
