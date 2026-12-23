import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/components/photo_picker.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/preview_note.dart';

class StoryCreateScreen extends ConsumerWidget {
  const StoryCreateScreen({super.key});

  Future<void> _photo(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
  ) async {
    final bytes = await pickPhoto(context, ref, source);
    if (bytes != null && context.mounted) {
      await context.push(AppRoutes.storyPhoto, extra: bytes);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      leading: const AppBackButton(fallback: AppRoutes.updates),
      title: const Text('New story'),
    ),
    body: CenteredPage(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 230,
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  flex: 3,
                  child: _Choice(
                    icon: Icons.photo_camera_rounded,
                    title: 'Camera',
                    message: 'Take a photo now',
                    isPrimary: true,
                    onTap: () => _photo(context, ref, ImageSource.camera),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: _Choice(
                    icon: Icons.photo_library_rounded,
                    title: 'Gallery',
                    message: 'Pick a photo',
                    onTap: () => _photo(context, ref, ImageSource.gallery),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 74 + MediaQuery.textScalerOf(context).scale(44),
            child: _Choice(
              icon: Icons.text_fields_rounded,
              title: 'Text',
              message: 'Write a few words on colour',
              onTap: () => context.push(AppRoutes.storyText),
            ),
          ),
          const SizedBox(height: 16),
          const PreviewNote(
            'Preview: your story shows on this device only and disappears when '
            'you restart the app.',
          ),
        ],
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final foreground = isPrimary ? Colors.white : context.palette.textPrimary;
    return Pressable(
      child: Material(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            color: context.palette.tint,
            gradient: isPrimary ? AppColors.brandGradient : null,
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    size: 32,
                    color: isPrimary ? Colors.white : context.colors.primary,
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.text.titleMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                      Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
