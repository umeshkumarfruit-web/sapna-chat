import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../presence/widgets/connection_banner.dart';
import '../widgets/app_bottom_bar.dart';
import '../widgets/app_sidebar.dart';

/// Hosts the four main sections: bottom bar on phones, sidebar otherwise.
class HomeShell extends ConsumerWidget {
  const HomeShell({required this.shell, required this.hasOpenChat, super.key});

  final StatefulNavigationShell shell;
  final bool hasOpenChat;

  void _select(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.isCompact;
    return Scaffold(
      // The conversation handles the keyboard itself.
      resizeToAvoidBottomInset: false,
      body: Row(
        children: [
          if (!compact)
            AppSidebar(currentIndex: shell.currentIndex, onSelected: _select),
          Expanded(
            child: Column(
              children: [
                Expanded(child: shell),
                const ConnectionBanner(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: compact && !hasOpenChat
          ? AppBottomBar(currentIndex: shell.currentIndex, onSelected: _select)
          : null,
    );
  }
}
