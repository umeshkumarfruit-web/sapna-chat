import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/pressable.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themeModeProvider);
    return SettingsPage(
      title: 'Theme settings',
      children: [
        const SizedBox(height: 8),
        Row(
          spacing: 10,
          children: [
            for (final (mode, icon, label) in const [
              (ThemeMode.light, Icons.light_mode_rounded, 'Light'),
              (ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
              (ThemeMode.system, Icons.brightness_auto_rounded, 'Device'),
            ])
              Expanded(
                child: _ModeCard(
                  icon: icon,
                  label: label,
                  isSelected: mode == selected,
                  onTap: () => ref.read(themeModeProvider.notifier).set(mode),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: 'Chats',
          children: [
            SettingsTile(
              icon: Icons.wallpaper_rounded,
              title: 'Chat wallpaper',
              subtitle: ref.watch(settingsProvider).wallpaper.label,
              onTap: () => context.push(AppRoutes.settingsWallpaper),
            ),
          ],
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: isSelected,
    child: Pressable(
      child: Material(
        color: isSelected ? context.palette.tint : context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: isSelected ? AppColors.primary : context.palette.divider,
            width: isSelected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(
              spacing: 8,
              children: [
                Icon(
                  icon,
                  size: 30,
                  color: isSelected
                      ? context.colors.primary
                      : context.palette.textSecondary,
                ),
                Text(label, style: context.text.titleSmall),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
