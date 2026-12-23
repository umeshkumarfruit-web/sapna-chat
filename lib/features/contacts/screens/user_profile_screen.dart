import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../models/contact_model.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/controllers/settings_controller.dart';
import '../controllers/contacts_controller.dart';
import '../widgets/contact_actions.dart';

/// Another person's profile.
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    final contact = contacts.value
        ?.where((c) => c.user.id == userId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.contacts),
      ),
      body: contact != null
          ? CenteredPage(child: _Body(contact: contact))
          : contacts.isLoading
          ? const Center(child: DreamDots())
          : const EmptyState(
              title: 'Person not found',
              message: 'This profile is not in the preview.',
            ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.contact});

  final ContactModel contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = contact.user;
    final isFriend = contact.status == ContactStatus.friend;
    final isBlocked = ref.watch(
      settingsProvider.select((s) => s.blockedIds.contains(user.id)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Center(child: AppAvatar.user(user, size: 128)),
        const SizedBox(height: 14),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall,
        ),
        Text(
          '@${user.username}',
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          user.isOnline ? 'Online' : DateLabels.lastSeen(user.lastSeen),
          textAlign: TextAlign.center,
          style: context.text.labelMedium?.copyWith(
            color: user.isOnline
                ? context.palette.accentText
                : context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        if (isFriend)
          Row(
            spacing: 10,
            children: [
              _QuickAction(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Message',
                onTap: () => openChat(context, ref, user.id),
              ),
              _QuickAction(
                icon: Icons.call_outlined,
                label: 'Audio',
                onTap: () =>
                    context.push(AppRoutes.call(user.id, CallType.audio)),
              ),
              _QuickAction(
                icon: Icons.videocam_outlined,
                label: 'Video',
                onTap: () =>
                    context.push(AppRoutes.call(user.id, CallType.video)),
              ),
            ],
          )
        else
          Center(child: ContactActions(contact: contact)),
        const SizedBox(height: 8),
        SettingsGroup(
          title: 'About',
          children: [
            SettingsTile(icon: Icons.format_quote_rounded, title: user.about),
            SettingsTile(
              icon: Icons.phone_outlined,
              title: user.phone,
              subtitle: 'Mobile',
            ),
          ],
        ),
        SettingsGroup(
          title: 'Privacy',
          children: [
            SettingsTile(
              icon: Icons.block_rounded,
              title: isBlocked
                  ? 'Unblock ${user.firstName}'
                  : 'Block ${user.firstName}',
              isDestructive: !isBlocked,
              onTap: () =>
                  ref.read(settingsProvider.notifier).toggleBlocked(user.id),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Pressable(
      child: Material(
        color: context.palette.tint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Column(
              spacing: 5,
              children: [
                Icon(icon, color: context.palette.accentText),
                Text(
                  label,
                  style: context.text.labelMedium?.copyWith(
                    color: context.palette.accentText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
