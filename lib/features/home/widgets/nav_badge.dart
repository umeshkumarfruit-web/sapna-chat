import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

/// Wraps a navigation icon with a count when there is one.
class NavBadge extends StatelessWidget {
  const NavBadge({required this.count, required this.child, super.key});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: count > 0,
    label: Text('$count'),
    backgroundColor: AppColors.primary,
    textColor: Colors.white,
    child: child,
  );
}
