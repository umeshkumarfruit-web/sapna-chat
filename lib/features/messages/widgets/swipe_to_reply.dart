import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';

/// Drag a message to the right to quote it.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({
    required this.child,
    required this.onReply,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final VoidCallback onReply;
  final bool enabled;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply> {
  static const double _trigger = 56;
  double _drag = 0;
  bool _dragging = false;

  void _update(DragUpdateDetails details) {
    final next = (_drag + details.delta.dx).clamp(0.0, _trigger * 1.3);
    if (_drag < _trigger && next >= _trigger) HapticFeedback.selectionClick();
    setState(() => _drag = next);
  }

  void _end() {
    if (_drag >= _trigger) widget.onReply();
    setState(() {
      _drag = 0;
      _dragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _dragging = true,
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: (_) => _end(),
      onHorizontalDragCancel: _end,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Opacity(
            opacity: (_drag / _trigger).clamp(0, 1),
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(
                Icons.reply_rounded,
                color: context.palette.accentText,
              ),
            ),
          ),
          AnimatedContainer(
            duration: _dragging ? Duration.zero : AppMotion.fast,
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_drag, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
