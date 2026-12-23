import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_logo.dart';

/// Looks like a QR code but encodes nothing.
class QrPlaceholder extends StatelessWidget {
  const QrPlaceholder({this.size = 208, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR code placeholder',
    child: Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.secondary, width: 2),
      ),
      child: CustomPaint(
        painter: const _QrPainter(),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(5),
            color: Colors.white,
            child: AppLogo(size: size * 0.18, showName: false),
          ),
        ),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter();

  static const int _cells = 21;

  static bool _inFinder(int x, int y) =>
      (x < 8 && y < 8) || (x > 12 && y < 8) || (x < 8 && y > 12);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _cells;
    final ink = Paint()..color = AppColors.textPrimary;
    for (var y = 0; y < _cells; y++) {
      for (var x = 0; x < _cells; x++) {
        if (_inFinder(x, y) || (x * 7 + y * 13 + x * y * 3) % 5 > 1) continue;
        canvas.drawCircle(
          Offset((x + 0.5) * cell, (y + 0.5) * cell),
          cell * 0.42,
          ink,
        );
      }
    }
    for (final (x, y) in const [(0, 0), (14, 0), (0, 14)]) {
      _finder(canvas, Offset(x * cell, y * cell), cell);
    }
  }

  void _finder(Canvas canvas, Offset at, double cell) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (at & Size.square(cell * 7)).deflate(cell / 2),
        Radius.circular(cell * 1.8),
      ),
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (at & Size.square(cell * 7)).deflate(cell * 2),
        Radius.circular(cell),
      ),
      Paint()..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => false;
}
