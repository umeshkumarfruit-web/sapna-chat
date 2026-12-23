import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../models/message_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../media_sharing/data/chat_media_repository.dart';

@immutable
class VoicePlayback {
  const VoicePlayback({
    this.messageId,
    this.isPlaying = false,
    this.isLoading = false,
    this.hasFailed = false,
    this.position = Duration.zero,
  });

  /// The note that is open in the player.
  final String? messageId;
  final bool isPlaying;
  final bool isLoading;
  final bool hasFailed;
  final Duration position;

  VoicePlayback copyWith({
    bool? isPlaying,
    bool? isLoading,
    bool? hasFailed,
    Duration? position,
  }) => VoicePlayback(
    messageId: messageId,
    isPlaying: isPlaying ?? this.isPlaying,
    isLoading: isLoading ?? this.isLoading,
    hasFailed: hasFailed ?? this.hasFailed,
    position: position ?? this.position,
  );
}

/// One player for the whole app, so two notes never talk at once.
final voicePlayerProvider =
    NotifierProvider<VoicePlayerController, VoicePlayback>(
      VoicePlayerController.new,
    );

class VoicePlayerController extends Notifier<VoicePlayback> {
  AudioPlayer? _player;
  final List<StreamSubscription<Object?>> _listeners = [];

  @override
  VoicePlayback build() {
    ref
      ..watch(userIdProvider)
      ..onDispose(() {
        for (final listener in _listeners) {
          unawaited(listener.cancel());
        }
        _listeners.clear();
        unawaited(_player?.dispose());
        _player = null;
      });
    return const VoicePlayback();
  }

  AudioPlayer _open() {
    final existing = _player;
    if (existing != null) return existing;
    final player = _player = AudioPlayer();
    _listeners
      ..add(
        player.positionStream.listen((position) {
          if (!state.isLoading) state = state.copyWith(position: position);
        }),
      )
      ..add(
        player.playerStateStream.listen((now) {
          if (state.isLoading) return;
          if (now.processingState == ProcessingState.completed) {
            unawaited(player.pause());
            unawaited(player.seek(Duration.zero));
            state = VoicePlayback(messageId: state.messageId);
          } else {
            state = state.copyWith(isPlaying: now.playing);
          }
        }),
      );
    return player;
  }

  Future<void> toggle(MessageModel message, {Duration? from}) async {
    final media = message.media;
    if (media == null || !message.isSaved) return;
    final isOpen = state.messageId == message.id && !state.hasFailed;
    if (isOpen && state.isLoading) return;
    if (isOpen && state.isPlaying) return _player!.pause();
    final player = _open();
    if (isOpen) {
      unawaited(player.play());
      return;
    }
    state = VoicePlayback(messageId: message.id, isLoading: true);
    try {
      await player.stop();
      final link = await ref.read(chatMediaRepositoryProvider).link(media.path);
      if (!ref.mounted || state.messageId != message.id) return;
      await player.setUrl(link);
      if (from != null) await player.seek(from);
      if (!ref.mounted || state.messageId != message.id) return;
      state = state.copyWith(isLoading: false, position: from);
      unawaited(player.play());
    } on Object catch (error) {
      // Each platform reports an unplayable file in its own way.
      debugPrint('Voice note not played: ${error.runtimeType}');
      if (ref.mounted && state.messageId == message.id) {
        state = VoicePlayback(messageId: message.id, hasFailed: true);
      }
    }
  }

  Future<void> seek(MessageModel message, Duration to) async {
    if (state.messageId == message.id && !state.isLoading) {
      state = state.copyWith(position: to);
      await _player?.seek(to);
    } else {
      await toggle(message, from: to);
    }
  }
}
