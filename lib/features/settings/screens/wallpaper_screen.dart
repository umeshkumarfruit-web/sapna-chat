import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/starfield.dart';
import '../controllers/settings_controller.dart';
import '../data/chat_wallpaper.dart';
import '../widgets/settings_page.dart';

class WallpaperScreen extends ConsumerWidget {
  const WallpaperScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(settingsProvider.select((s) => s.wallpaper));
    return SettingsPage(
      title: 'Chat wallpaper',
      children: [
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 210,
            mainAxisExtent: 186 + MediaQuery.textScalerOf(context).scale(22),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          children: [
            for (final wallpaper in ChatWallpaper.values)
              _Sample(
                wallpaper: wallpaper,
                isSelected: wallpaper == selected,
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(wallpaper: wallpaper)),
              ),
          ],
        ),
      ],
    );
  }
}

class _Sample extends StatelessWidget {
  const _Sample({
    required this.wallpaper,
    required this.isSelected,
    required this.onTap,
  });

  final ChatWallpaper wallpaper;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget bubble(double width, {required bool mine}) => Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: width,
        height: 24,
        decoration: BoxDecoration(
          color: mine
              ? context.palette.sentBubble
              : context.palette.receivedBubble,
          borderRadius: BorderRadius.circular(12),
          border: mine ? null : Border.all(color: context.palette.divider),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      child: Pressable(
        child: Material(
          color: wallpaper.color(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(
              color: isSelected ? AppColors.primary : context.palette.divider,
              width: isSelected ? 3 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                if (wallpaper.hasPattern)
                  const Positioned.fill(child: Starfield()),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    spacing: 8,
                    children: [
                      const SizedBox(height: 22),
                      bubble(86, mine: false),
                      bubble(64, mine: true),
                      bubble(48, mine: false),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              wallpaper.label,
                              style: context.text.titleSmall,
                            ),
                          ),
                          if (isSelected)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
