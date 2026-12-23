import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/app_providers.dart';

import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../authentication/providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/my_avatar_editor.dart';
import '../widgets/share_profile_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(profileProvider.notifier).refresh();
    } on AppException catch (error) {
      if (context.mounted) AppFeedback.show(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final email = ref.watch(authProvider.select((s) => s.user?.email)) ?? '';
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('My profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: CenteredPage(
        child: RefreshIndicator(
          onRefresh: () => _refresh(context, ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Stack(
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    height: 116,
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 42),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: context.theme.scaffoldBackgroundColor,
                        shape: BoxShape.circle,
                      ),
                      child: const MyAvatarEditor(size: 138),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                user.name,
                textAlign: TextAlign.center,
                style: context.text.headlineMedium,
              ),
              Text(
                '@${user.username}',
                textAlign: TextAlign.center,
                style: context.text.bodyLarge?.copyWith(
                  color: context.palette.textSecondary,
                ),
              ),
              if (user.about.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  user.about,
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge,
                ),
              ],
              const SizedBox(height: 20),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.profileEdit),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      label: const Text('Edit profile'),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => showShareProfileSheet(context, user),
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Details',
                children: [
                  if (user.phone.isNotEmpty)
                    SettingsTile(
                      icon: Icons.phone_outlined,
                      title: user.phone,
                      subtitle: 'Mobile number, only you can see it',
                    )
                  else if (email.isNotEmpty)
                    SettingsTile(
                      icon: Icons.mail_outline_rounded,
                      title: email,
                      subtitle: 'Google account, only you can see it',
                    ),
                  SettingsTile(
                    icon: Icons.qr_code_2_rounded,
                    title: 'My QR code',
                    subtitle: 'Design preview, not scannable yet',
                    onTap: () => showShareProfileSheet(context, user),
                  ),
                  SettingsTile(
                    icon: Icons.shield_outlined,
                    title: 'Privacy settings',
                    subtitle: 'Last seen, photo, read receipts',
                    onTap: () => context.push(AppRoutes.settingsPrivacy),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
