import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

/// Plays a short rise-and-fade once, when the widget first appears.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    required this.child,
    this.offset = const Offset(0, 14),
    this.duration = const Duration(milliseconds: 260),
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final Offset offset;
  final Duration duration;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || context.reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: offset * (1 - t), child: child),
      ),
      child: child,
    );
  }
}
