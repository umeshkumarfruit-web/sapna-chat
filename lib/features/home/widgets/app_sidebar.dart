import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../friend_requests/providers/friend_requests_provider.dart';
import 'home_destinations.dart';
import 'nav_badge.dart';

/// Icon rail on tablets, labelled sidebar on desktops.
class AppSidebar extends ConsumerWidget {
  const AppSidebar({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = context.isExpanded;
    final me = ref.watch(currentUserProvider);
    final isDark = context.theme.brightness == Brightness.dark;
    final counts = [
      ref.watch(unreadChatsProvider),
      0,
      0,
      ref.watch(pendingRequestsProvider),
    ];
    return Container(
      width: wide ? 232 : 84,
      decoration: BoxDecoration(
        color: context.theme.scaffoldBackgroundColor,
        border: Border(right: BorderSide(color: context.palette.divider)),
      ),
      child: SafeArea(
        right: false,
        // Scrolls on a phone that lies on its side.
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20, left: 4),
                      child: Align(
                        alignment: wide
                            ? Alignment.centerLeft
                            : Alignment.center,
                        child: AppLogo(size: 38, showName: wide),
                      ),
                    ),
                    for (final (i, item) in homeDestinations.indexed)
                      _SidebarItem(
                        icon: i == currentIndex ? item.selected : item.icon,
                        label: item.label,
                        count: counts[i],
                        isSelected: i == currentIndex,
                        onTap: () => onSelected(i),
                      ),
                    const Spacer(),
                    _SidebarItem(
                      icon: isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      label: isDark ? 'Light mode' : 'Dark mode',
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .set(isDark ? ThemeMode.light : ThemeMode.dark),
                    ),
                    _SidebarItem(
                      icon: Icons.settings_outlined,
                      label: 'Settings',
                      onTap: () => context.push(AppRoutes.settings),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => context.push(AppRoutes.profile),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Row(
                          mainAxisAlignment: wide
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          spacing: 11,
                          children: [
                            AppAvatar.user(me, size: 40),
                            if (wide)
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      me.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.titleSmall,
                                    ),
                                    Text(
                                      '@${me.username}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
    this.isSelected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int count;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final wide = context.isExpanded;
    final item = Semantics(
      button: true,
      selected: isSelected,
      label: wide ? null : label,
      child: Material(
        color: isSelected ? context.palette.tint : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 14 : 0,
              vertical: 13,
            ),
            child: Row(
              mainAxisAlignment: wide
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              spacing: 14,
              children: [
                NavBadge(
                  count: count,
                  child: Icon(
                    icon,
                    color: isSelected
                        ? context.colors.primary
                        : context.palette.textSecondary,
                  ),
                ),
                if (wide)
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall?.copyWith(
                        color: isSelected ? context.palette.accentText : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return wide
        ? item
        : Tooltip(message: label, excludeFromSemantics: true, child: item);
  }
}
