import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/theme/app_colors.dart';

class PageDots extends StatelessWidget {
  const PageDots({required this.count, required this.index, super.key});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Page ${index + 1} of $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 7,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppMotion.medium,
            curve: Curves.easeOutCubic,
            width: i == index ? 28 : 8,
            height: 8,
            decoration: ShapeDecoration(
              color: i == index
                  ? AppColors.primary
                  : AppColors.secondary.withValues(alpha: 0.35),
              shape: const StadiumBorder(),
            ),
          ),
      ],
    ),
  );
}
