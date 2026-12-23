import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';

/// Voice note preview. Play moves the waveform only: there is no audio yet.
class VoiceNote extends StatefulWidget {
  const VoiceNote({required this.message, super.key});

  final MessageModel message;

  @override
  State<VoiceNote> createState() => _VoiceNoteState();
}

class _VoiceNoteState extends State<VoiceNote>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: widget.message.voiceLength,
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _controller.reset();
        setState(() {});
      });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    _controller.isAnimating ? _controller.stop() : _controller.forward();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final playing = _controller.isAnimating;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        IconButton.filled(
          tooltip: playing ? 'Pause preview' : 'Play preview, no sound',
          onPressed: _toggle,
          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        ),
        Flexible(
          child: SizedBox(
            width: 150,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  CustomPaint(
                    size: const Size(double.infinity, 30),
                    painter: _WavePainter(
                      seed: widget.message.id.hashCode,
                      progress: _controller.value,
                      played: AppColors.primary,
                      rest: context.palette.textPrimary.withValues(alpha: 0.28),
                    ),
                  ),
                  Text(
                    DateLabels.duration(
                      _controller.value == 0
                          ? widget.message.voiceLength
                          : widget.message.voiceLength * _controller.value,
                    ),
                    style: context.text.labelSmall?.copyWith(
                      color: context.palette.textPrimary.withValues(
                        alpha: 0.66,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.seed,
    required this.progress,
    required this.played,
    required this.rest,
  });

  final int seed;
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
    var value = seed & 0x7fff;
    for (var i = 0; i < bars; i++) {
      value = (value * 1103 + 12345) & 0x7fff;
      final height = 4 + (value % 100) / 100 * (size.height - 8);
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
      old.progress != progress || old.rest != rest;
}
