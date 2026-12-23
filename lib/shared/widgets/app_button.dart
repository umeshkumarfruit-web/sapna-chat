import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import 'pressable.dart';

/// Full-width primary button with a loading state.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Pressable(
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: isLoading ? () {} : onPressed,
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          child: isLoading
              ? Semantics(
                  label: '$label, loading',
                  child: const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: Colors.white,
                    ),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (icon != null) Icon(icon, size: 20),
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
        ),
      ),
    ),
  );
}
