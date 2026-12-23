import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_colors.dart';

/// The logo's idea as a loader: two typing dots, then a dream star.
class DreamDots extends StatefulWidget {
  const DreamDots({this.size = 10, this.color = AppColors.primary, super.key});

  /// Diameter of one dot.
  final double size;
  final Color color;

  @override
  State<DreamDots> createState() => _DreamDotsState();
}

class _DreamDotsState extends State<DreamDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _controller.stop() : _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.size * 5.6, widget.size * 3),
        painter: _DreamDotsPainter(_controller, widget.color, widget.size),
      ),
    ),
  );
}

class _DreamDotsPainter extends CustomPainter {
  _DreamDotsPainter(this.animation, this.color, this.dot)
    : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var i = 0; i < 3; i++) {
      final phase = (animation.value - i * 0.16) % 1.0;
      final lift = phase < 0.5 ? math.sin(phase * 2 * math.pi) : 0.0;
      final y = size.height / 2 - lift * dot * 0.7;
      if (i < 2) {
        canvas.drawCircle(Offset(dot * (0.6 + i * 1.6), y), dot / 2, paint);
      } else {
        final center = Offset(dot * 4.3, y);
        canvas.drawPath(starPath(center, dot * (1.1 + lift * 0.2)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DreamDotsPainter old) =>
      old.color != color || old.dot != dot;
}

/// The four-point star from the logo.
Path starPath(Offset c, double r) {
  final k = r * 0.16;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r)
    ..close();
}
