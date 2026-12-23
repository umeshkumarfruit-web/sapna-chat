import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_colors.dart';

/// Draws one arc per story around [child]. Unseen arcs are orange, and the
/// ring draws itself in when it first appears.
class StoryRing extends StatelessWidget {
  const StoryRing({
    required this.child,
    required this.total,
    required this.seen,
    this.size = 66,
    super.key,
  });

  final Widget child;
  final int total;
  final int seen;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: context.reduceMotion ? 1 : 0, end: 1),
    duration: AppMotion.slow * 1.6,
    curve: Curves.easeOutCubic,
    builder: (_, progress, child) => CustomPaint(
      size: Size.square(size),
      foregroundPainter: _RingPainter(
        total: total,
        seen: seen,
        progress: progress,
        seenColor: context.colors.outline,
      ),
      child: child,
    ),
    child: SizedBox.square(
      dimension: size,
      child: Padding(padding: const EdgeInsets.all(5.5), child: child),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.total,
    required this.seen,
    required this.progress,
    required this.seenColor,
  });

  final int total;
  final int seen;
  final double progress;
  final Color seenColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;
    const stroke = 2.8;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final gap = total == 1 ? 0.0 : 0.2;
    final step = 2 * math.pi / total;
    final fresh = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = AppColors.brandGradient.createShader(rect);
    final viewed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke - 0.8
      ..strokeCap = StrokeCap.round
      ..color = seenColor;
    for (var i = 0; i < total; i++) {
      canvas.drawArc(
        rect,
        -math.pi / 2 + i * step + gap / 2,
        (step - gap) * progress,
        false,
        i < seen ? viewed : fresh,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.seen != seen ||
      old.total != total ||
      old.seenColor != seenColor;
}
