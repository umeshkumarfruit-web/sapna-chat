import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_colors.dart';
import 'dream_dots.dart';

/// The default chat wallpaper: sparse dream stars from the logo.
class Starfield extends StatelessWidget {
  const Starfield({this.child, super.key});

  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StarfieldPainter(
      AppColors.primary.withValues(
        alpha: context.theme.brightness == Brightness.dark ? 0.07 : 0.1,
      ),
    ),
    child: child,
  );
}

class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    var row = 0;
    for (var y = 30.0; y < size.height; y += 74, row++) {
      for (var x = row.isEven ? 34.0 : 82.0; x < size.width; x += 96) {
        final big = ((x + y) ~/ 10) % 3 == 0;
        canvas.drawPath(starPath(Offset(x, y), big ? 10 : 5.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarfieldPainter old) => old.color != color;
}
