import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/pressable.dart';

/// Round call control with a label below it.
class CallButton extends StatelessWidget {
  const CallButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isActive = false,
    this.color,
    this.size = 62,
    super.key,
  });

  const CallButton.end({required VoidCallback onPressed, Key? key})
    : this(
        icon: Icons.call_end_rounded,
        label: 'End',
        onPressed: onPressed,
        color: AppColors.error,
        key: key,
      );

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// Active toggles turn white with a dark icon.
  final bool isActive;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: color == null ? isActive : null,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: Pressable(
      scale: 0.9,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          AnimatedContainer(
            duration: AppMotion.fast,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color ?? (isActive ? Colors.white : Colors.white24),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: Icon(
                  icon,
                  size: size * 0.44,
                  color: isActive ? AppColors.textPrimary : Colors.white,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: onPressed,
            child: Text(
              label,
              style: context.text.labelMedium?.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}
