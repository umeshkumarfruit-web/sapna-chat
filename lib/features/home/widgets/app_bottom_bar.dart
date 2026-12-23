import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/pressable.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../friend_requests/providers/friend_requests_provider.dart';
import 'home_destinations.dart';
import 'nav_badge.dart';

class AppBottomBar extends ConsumerWidget {
  const AppBottomBar({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = [
      ref.watch(unreadChatsProvider),
      0,
      0,
      ref.watch(pendingRequestsProvider),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.theme.scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: context.palette.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              for (final (i, item) in homeDestinations.indexed)
                Expanded(
                  child: _Item(
                    item: item,
                    count: counts[i],
                    isSelected: i == currentIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.item,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final HomeDestination item;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.palette.accentText
        : context.palette.textSecondary;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Pressable(
        scale: 0.92,
        child: InkResponse(
          onTap: onTap,
          radius: 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 3,
            children: [
              AnimatedContainer(
                duration: AppMotion.medium,
                curve: Curves.easeOutCubic,
                width: isSelected ? 60 : 38,
                height: 32,
                decoration: ShapeDecoration(
                  color: isSelected
                      ? context.palette.tint
                      : context.palette.tint.withValues(alpha: 0),
                  shape: const StadiumBorder(),
                ),
                child: Center(
                  child: NavBadge(
                    count: count,
                    child: Icon(
                      isSelected ? item.selected : item.icon,
                      size: 23,
                      color: isSelected ? context.colors.primary : color,
                    ),
                  ),
                ),
              ),
              Text(
                item.label,
                style: context.text.labelSmall?.copyWith(
                  color: color,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
