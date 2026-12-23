import 'package:material_ui/material_ui.dart';

import '../../core/utils/breakpoints.dart';

/// Keeps forms and settings in a readable column on wide screens.
class CenteredPage extends StatelessWidget {
  const CenteredPage({
    required this.child,
    this.maxWidth = Breakpoints.readable,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
