import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/app_avatar.dart';
import 'photo_picker.dart';

/// An avatar with a camera button. The caller decides what to do with a photo.
class AvatarEditor extends ConsumerWidget {
  const AvatarEditor({
    required this.onPicked,
    this.image = '',
    this.bytes,
    this.onRemoved,
    this.isBusy = false,
    this.size = 116,
    super.key,
  });

  final String image;
  final Uint8List? bytes;
  final ValueChanged<Uint8List> onPicked;

  /// Offers Remove photo when set.
  final VoidCallback? onRemoved;
  final bool isBusy;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        AppAvatar(image: image, bytes: bytes, size: size),
        if (isBusy)
          Positioned.fill(
            child: Semantics(
              label: 'Saving photo',
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black38,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
            ),
          ),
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
              onPressed: isBusy
                  ? null
                  : () async {
                      final bytes = await choosePhoto(
                        context,
                        ref,
                        title: 'Profile picture',
                        onRemoved: onRemoved,
                      );
                      if (bytes != null) onPicked(bytes);
                    },
            ),
          ),
        ),
      ],
    ),
  );
}
