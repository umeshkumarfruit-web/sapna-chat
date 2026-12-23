import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../contacts/controllers/contacts_controller.dart';
import '../../contacts/widgets/contact_actions.dart';
import '../../presence/providers/presence_provider.dart';

/// Friends who are online now, led by my own avatar.
class OnlineStrip extends ConsumerWidget {
  const OnlineStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final online = [
      // Each friend costs a channel, so only the first ones are asked.
      for (final friend
          in ref.watch(friendsProvider).where((f) => f.canSeePresence).take(30))
        if (ref.watch(userOnlineProvider(friend.user.id)).value ?? false)
          friend.user,
    ];
    return SizedBox(
      height: 76 + MediaQuery.textScalerOf(context).scale(20),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
        children: [
          _Person(
            avatar: AppAvatar.user(me, size: 54),
            label: 'You',
            onTap: () => context.push(AppRoutes.profile),
          ),
          for (final user in online)
            _Person(
              avatar: AppAvatar(image: user.avatar, isOnline: true, size: 54),
              label: user.firstName,
              onTap: () => openChat(context, ref, user.id),
            ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({
    required this.avatar,
    required this.label,
    required this.onTap,
  });

  final Widget avatar;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 72,
      child: Column(
        spacing: 6,
        children: [
          avatar,
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelSmall?.copyWith(
              color: context.palette.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );
}
