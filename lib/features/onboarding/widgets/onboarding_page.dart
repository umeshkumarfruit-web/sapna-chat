import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';

class OnboardingContent {
  const OnboardingContent({
    required this.image,
    required this.title,
    required this.message,
  });

  final String image;
  final String title;
  final String message;
}

/// One page. The picture moves slower than the text while swiping.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({
    required this.content,
    required this.index,
    required this.controller,
    super.key,
  });

  final OnboardingContent content;
  final int index;
  final PageController controller;

  double get _offset {
    if (!controller.hasClients || !controller.position.haveDimensions) return 0;
    return (controller.page ?? 0) - index;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final landscape = box.maxWidth > box.maxHeight * 1.25;
      final picture = AnimatedBuilder(
        animation: controller,
        child: SvgPicture.asset(content.image, excludeFromSemantics: true),
        builder: (_, child) {
          final t = _offset.clamp(-1.0, 1.0);
          return Transform.translate(
            offset: Offset(t * box.maxWidth * 0.3, 0),
            child: Transform.scale(scale: 1 - t.abs() * 0.16, child: child),
          );
        },
      );
      final words = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: landscape
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        spacing: 12,
        children: [
          Text(
            content.title,
            textAlign: landscape ? TextAlign.start : TextAlign.center,
            style: landscape
                ? context.text.displaySmall
                : context.text.headlineMedium,
          ),
          Text(
            content.message,
            textAlign: landscape ? TextAlign.start : TextAlign.center,
            style: context.text.bodyLarge?.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
        ],
      );
      if (landscape) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Row(
                spacing: 48,
                children: [
                  Expanded(flex: 6, child: picture),
                  Expanded(flex: 5, child: SingleChildScrollView(child: words)),
                ],
              ),
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 18),
        child: Column(
          children: [
            Expanded(child: Center(child: picture)),
            const SizedBox(height: 18),
            ConstrainedBox(
              // Large text scrolls instead of pushing the picture out.
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: box.maxHeight * 0.6,
              ),
              child: SingleChildScrollView(child: words),
            ),
          ],
        ),
      );
    },
  );
}
