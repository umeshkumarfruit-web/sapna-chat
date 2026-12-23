import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';

/// Shrinks its child slightly while a pointer is down. It only listens, so the
/// child keeps its own tap handling and ink.
class Pressable extends StatefulWidget {
  const Pressable({required this.child, this.scale = 0.96, super.key});

  final Widget child;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: AppMotion.fast,
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}
