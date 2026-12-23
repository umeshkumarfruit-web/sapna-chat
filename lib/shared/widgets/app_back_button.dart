import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_routes.dart';

/// Goes back, or to [fallback] when the page was opened directly, for example
/// by a web refresh or a shared link.
class AppBackButton extends StatelessWidget {
  const AppBackButton({this.fallback = AppRoutes.chats, super.key});

  final String fallback;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Back',
    icon: const Icon(Icons.arrow_back_rounded),
    onPressed: () => context.canPop() ? context.pop() : context.go(fallback),
  );
}
