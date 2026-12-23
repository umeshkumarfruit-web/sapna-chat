import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

/// Sweeps a soft highlight across placeholder shapes.
class Shimmer extends StatefulWidget {
  const Shimmer({required this.child, super.key});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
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
  Widget build(BuildContext context) {
    final palette = context.palette;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (_, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final x = -1.5 + _controller.value * 3;
            return LinearGradient(
              begin: Alignment(x - 0.6, -0.2),
              end: Alignment(x + 0.6, 0.2),
              colors: [
                palette.shimmerBase,
                palette.shimmerHighlight,
                palette.shimmerBase,
              ],
            ).createShader(bounds);
          },
          child: child,
        ),
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    required this.width,
    required this.height,
    this.radius = 8,
    super.key,
  });

  const SkeletonBox.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = size;

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.palette.shimmerBase,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Placeholder rows shaped like chats, calls and contacts.
class SkeletonList extends StatelessWidget {
  const SkeletonList({this.count = 8, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Shimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                spacing: 14,
                children: [
                  const SkeletonBox.circle(52),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 9,
                      children: [
                        SkeletonBox(width: 110.0 + (i % 3) * 26, height: 13),
                        SkeletonBox(width: 190.0 - (i % 4) * 18, height: 11),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
