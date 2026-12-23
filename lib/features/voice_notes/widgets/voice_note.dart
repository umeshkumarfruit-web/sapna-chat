import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../controllers/voice_player.dart';

/// A voice note with play, pause and a waveform to seek on.
class VoiceNote extends ConsumerWidget {
  const VoiceNote({required this.message, super.key});

  static const double _width = 160;
  final MessageModel message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(
      voicePlayerProvider.select((p) => p.messageId == message.id ? p : null),
    );
    final length = message.media?.duration ?? Duration.zero;
    final position = playback?.position ?? Duration.zero;
    final progress = length == Duration.zero
        ? 0.0
        : (position.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0);
    final isPlaying = playback?.isPlaying ?? false;
    final player = ref.read(voicePlayerProvider.notifier);

    void seekTo(double x) =>
        player.seek(message, length * (x / _width).clamp(0.0, 1.0));

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        IconButton.filled(
          tooltip: isPlaying ? 'Pause' : 'Play voice message',
          onPressed: message.isSaved ? () => player.toggle(message) : null,
          icon: playback?.isLoading ?? false
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
        ),
        Flexible(
          child: SizedBox(
            width: _width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: message.isSaved
                      ? (tap) => seekTo(tap.localPosition.dx)
                      : null,
                  child: CustomPaint(
                    size: const Size(double.infinity, 30),
                    painter: _WavePainter(
                      levels: message.media?.waveform ?? const [],
                      progress: progress,
                      played: AppColors.primary,
                      rest: context.palette.textPrimary.withValues(alpha: 0.28),
                    ),
                  ),
                ),
                Text(
                  playback?.hasFailed ?? false
                      ? 'Could not be played'
                      : DateLabels.duration(
                          position == Duration.zero ? length : position,
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall?.copyWith(
                    color: context.palette.textPrimary.withValues(alpha: 0.66),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.levels,
    required this.progress,
    required this.played,
    required this.rest,
  });

  final List<int> levels;
  final double progress;
  final Color played;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 27;
    final step = size.width / bars;
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < bars; i++) {
      final level = levels.isEmpty ? 20 : levels[i * levels.length ~/ bars];
      final height = 4 + level / 100 * (size.height - 8);
      paint.color = i / bars < progress ? played : rest;
      final x = step * (i + 0.5);
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.progress != progress || old.rest != rest || old.levels != levels;
}
