import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_logo.dart';

typedef HomeMenuItem = ({String label, VoidCallback onTap});

/// Top bar of the four sections: brand or title, search, menu, my avatar.
class HomeAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const HomeAppBar({
    this.title,
    this.onSearch,
    this.menu = const [],
    super.key,
  });

  /// Defaults to the logo on phones and "Chats" beside the sidebar.
  final String? title;
  final VoidCallback? onSearch;
  final List<HomeMenuItem> menu;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.isCompact;
    final items = <HomeMenuItem>[
      ...menu,
      (label: 'New story', onTap: () => context.push(AppRoutes.storyCreate)),
      (label: 'Archived chats', onTap: () => context.push(AppRoutes.archived)),
      (label: 'Settings', onTap: () => context.push(AppRoutes.settings)),
    ];
    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      title: title == null && compact
          ? const AppLogo(size: 36)
          : Text(title ?? 'Chats', style: context.text.headlineSmall),
      actions: [
        if (onSearch != null)
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: onSearch,
          ),
        PopupMenuButton<VoidCallback>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            for (final item in items)
              PopupMenuItem(value: item.onTap, child: Text(item.label)),
          ],
        ),
        if (compact)
          IconButton(
            tooltip: 'My profile',
            onPressed: () => context.push(AppRoutes.profile),
            icon: AppAvatar.user(
              ref.watch(currentUserProvider),
              size: 34,
              showStatus: false,
            ),
          ),
        const SizedBox(width: 6),
      ],
    );
  }
}
