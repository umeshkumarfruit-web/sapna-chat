import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';

/// App bar plus a centred, scrolling column. Used by every settings page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    required this.title,
    required this.children,
    this.fallback = AppRoutes.settings,
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// Where Back leads when the page was opened directly.
  final String fallback;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: AppBackButton(fallback: fallback),
      title: Text(title),
    ),
    body: CenteredPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: children,
      ),
    ),
  );
}
