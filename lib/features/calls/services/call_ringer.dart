import 'dart:async';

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
    _play('assets/sounds/ringtone.wav');
    unawaited(HapticFeedback.vibrate());
    _buzz = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(HapticFeedback.vibrate()),
    );
  }

  void outgoing() => _play('assets/sounds/ringback.wav');

  void _play(String asset) {
    stop();
    final player = _player = AudioPlayer();
    unawaited(() async {
      try {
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
