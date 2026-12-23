import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';

/// Large avatar with rings that travel outwards.
class PulsingAvatar extends StatefulWidget {
  const PulsingAvatar({required this.user, this.size = 156, super.key});

  final UserModel user;
  final double size;

  @override
  State<PulsingAvatar> createState() => _PulsingAvatarState();
}

class _PulsingAvatarState extends State<PulsingAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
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
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PulsePainter(_controller, widget.size / 2),
      child: Padding(
        padding: EdgeInsets.all(widget.size * 0.34),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: AppAvatar.user(
            widget.user,
            size: widget.size,
            showStatus: false,
          ),
        ),
      ),
    ),
  );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.animation, this.radius) : super(repaint: animation);

  final Animation<double> animation;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final t = (animation.value + i / 3) % 1;
      canvas.drawCircle(
        center,
        radius * (1 + t * 0.68),
        Paint()..color = AppColors.secondary.withValues(alpha: (1 - t) * 0.34),
      );
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.radius != radius;
}
