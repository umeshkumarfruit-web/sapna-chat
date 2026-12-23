import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../models/contact_model.dart';
import '../../../models/user_model.dart';
import '../../../providers/app_providers.dart';
import '../../../services/mock/sample_users.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/preview_note.dart';
import '../../../shared/widgets/state_views.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../calls/widgets/start_call.dart';
import '../../profile/screens/profile_screen.dart';
import '../controllers/contact_actions_controller.dart';
import '../controllers/contacts_controller.dart';
import '../widgets/contact_actions.dart';
import '../widgets/live_presence.dart';

/// Another person's profile.
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (userId == ref.watch(userIdProvider)) return const ProfileScreen();
    // People from the sample stories open here too.
    final sample = userId == SampleUsers.meId
        ? null
        : ref.watch(usersProvider)[userId];
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.contacts),
      ),
      body: CenteredPage(
        child: sample != null
            ? _SampleBody(user: sample)
            : AsyncView(
                value: ref.watch(userProfileProvider(userId)),
                errorMessage: 'This profile could not be loaded.',
                onRetry: () => ref.invalidate(userProfileProvider(userId)),
                builder: (contact) => contact == null
                    ? const EmptyState(
                        title: 'Person not found',
                        message: 'This profile is not available.',
                      )
                    : _Body(
                        contact: contact.updatedFrom(
                          ref.watch(connectionsByIdProvider),
                        ),
                      ),
              ),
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
    final isBlocked = contact.status == ContactStatus.blocked;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        _Header(
          user: user,
          avatar: ContactAvatar(contact: contact, size: 128),
          status: PresenceText(
            contact: contact,
            showLastSeen: true,
            style: context.text.labelMedium,
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        AnimatedSwitcher(
          duration: AppMotion.medium,
          child: _Connection(key: ValueKey(contact.status), contact: contact),
        ),
        if (user.about.isNotEmpty)
          SettingsGroup(
            title: 'About',
            children: [
              SettingsTile(icon: Icons.format_quote_rounded, title: user.about),
            ],
          ),
        if (!isBlocked)
          SettingsGroup(
            title: 'Privacy',
            children: [
              SettingsTile(
                icon: Icons.block_rounded,
                title: 'Block ${user.firstName}',
                isDestructive: true,
                onTap: () => runContactAction(
                  context,
                  ref,
                  ContactAction.block,
                  contact,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.user,
    required this.avatar,
    required this.status,
  });

  final UserModel user;
  final Widget avatar;
  final Widget status;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      avatar,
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
      status,
    ],
  );
}

/// Where the two people stand, with only the actions that are possible now.
class _Connection extends ConsumerWidget {
  const _Connection({required this.contact, super.key});

  final ContactModel contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBusy = ref.watch(
      contactActionsProvider.select((ids) => ids.contains(contact.user.id)),
    );
    VoidCallback? run(ContactAction action) =>
        isBusy ? null : () => runContactAction(context, ref, action, contact);
    Widget secondary(String label, ContactAction action) => SizedBox(
      width: double.infinity,
      child: OutlinedButton(onPressed: run(action), child: Text(label)),
    );

    return Column(
      spacing: 10,
      children: switch (contact.status) {
        ContactStatus.none => [
          AppButton(
            label: 'Add friend',
            icon: Icons.person_add_alt_1_rounded,
            isLoading: isBusy,
            onPressed: run(ContactAction.send),
          ),
        ],
        ContactStatus.requestSent => [
          const _StatusLabel(Icons.schedule_rounded, 'Request sent'),
          secondary('Cancel request', ContactAction.cancel),
        ],
        ContactStatus.requestReceived => [
          _StatusLabel(
            Icons.waving_hand_outlined,
            '${contact.user.firstName} wants to be friends',
          ),
          AppButton(
            label: 'Accept request',
            isLoading: isBusy,
            onPressed: run(ContactAction.accept),
          ),
          secondary('Reject request', ContactAction.reject),
        ],
        ContactStatus.friend => [
          const _StatusLabel(Icons.people_rounded, 'Friends'),
          AppButton(
            label: 'Message',
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: isBusy
                ? null
                : () => openChat(context, ref, contact.user.id),
          ),
          Row(
            spacing: 10,
            children: [
              _QuickAction(
                icon: Icons.call_outlined,
                label: 'Audio',
                onTap: () =>
                    startCall(context, ref, contact.user, CallType.audio),
              ),
              _QuickAction(
                icon: Icons.videocam_outlined,
                label: 'Video',
                onTap: () =>
                    startCall(context, ref, contact.user, CallType.video),
              ),
            ],
          ),
          secondary('Remove friend', ContactAction.remove),
        ],
        ContactStatus.blocked => [
          const _StatusLabel(Icons.block_rounded, 'You blocked this person'),
          secondary('Unblock', ContactAction.unblock),
        ],
      },
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    decoration: ShapeDecoration(
      color: context.palette.tint,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Icon(icon, size: 18, color: context.palette.accentText),
        Flexible(
          child: Text(
            label,
            style: context.text.labelMedium?.copyWith(
              color: context.palette.accentText,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Someone from the sample stories.
class _SampleBody extends StatelessWidget {
  const _SampleBody({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
    children: [
      _Header(
        user: user,
        avatar: AppAvatar.user(user, size: 128),
        status: Text(
          user.isOnline ? 'Online' : DateLabels.lastSeen(user.lastSeen),
          style: context.text.labelMedium?.copyWith(
            color: user.isOnline
                ? context.palette.accentText
                : context.palette.textSecondary,
          ),
        ),
      ),
      const SizedBox(height: AppSpace.xl),
      SettingsGroup(
        title: 'About',
        children: [
          SettingsTile(icon: Icons.format_quote_rounded, title: user.about),
        ],
      ),
      const SizedBox(height: 16),
      const PreviewNote(
        'An invented person from the sample stories. Your real friends are '
        'under Contacts.',
      ),
    ],
  );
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
