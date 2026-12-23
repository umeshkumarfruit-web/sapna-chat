import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../widgets/app_avatar.dart';
import 'photo_picker.dart';

/// My avatar with a camera button. The new photo stays on this device.
class AvatarEditor extends ConsumerWidget {
  const AvatarEditor({this.size = 116, super.key});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AppAvatar.user(user, size: size, showStatus: false),
          Positioned(
            right: -4,
            bottom: -2,
            child: Container(
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.theme.scaffoldBackgroundColor,
                  width: 3,
                ),
              ),
              child: IconButton(
                tooltip: 'Change profile picture',
                color: Colors.white,
                iconSize: 21,
                icon: const Icon(Icons.photo_camera_rounded),
                onPressed: () async {
                  final bytes = await choosePhoto(
                    context,
                    ref,
                    title: 'Profile picture',
                  );
                  if (bytes == null) return;
                  final latest = ref.read(currentUserProvider);
                  ref
                      .read(currentUserProvider.notifier)
                      .update(latest.copyWith(avatarBytes: bytes));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
