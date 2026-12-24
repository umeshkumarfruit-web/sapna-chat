import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../core/helpers/app_feedback.dart';
import '../../providers/app_providers.dart';
import '../../services/media_service.dart';
import 'action_sheet.dart';

enum _PhotoChoice { camera, gallery, remove }

/// Asks for camera or gallery, then returns the chosen photo. With [onRemoved]
/// it also offers to remove the current one.
Future<Uint8List?> choosePhoto(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Add a photo',
  VoidCallback? onRemoved,
}) async {
  final choice = await showActionSheet<_PhotoChoice>(
    context,
    title: title,
    actions: [
      const SheetAction(
        icon: Icons.photo_camera_outlined,
        label: 'Take a photo',
        value: _PhotoChoice.camera,
      ),
      const SheetAction(
        icon: Icons.photo_library_outlined,
        label: 'Choose from gallery',
        value: _PhotoChoice.gallery,
      ),
      if (onRemoved != null)
        const SheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'Remove photo',
          value: _PhotoChoice.remove,
          isDestructive: true,
        ),
    ],
  );
  if (!context.mounted) return null;
  switch (choice) {
    case _PhotoChoice.camera:
      return pickPhoto(context, ref, ImageSource.camera);
    case _PhotoChoice.gallery:
      return pickPhoto(context, ref, ImageSource.gallery);
    case _PhotoChoice.remove:
      onRemoved?.call();
      return null;
    case null:
      return null;
  }
}

/// Opens [source] directly and explains any failure.
Future<Uint8List?> pickPhoto(
  BuildContext context,
  WidgetRef ref,
  ImageSource source,
) async {
  final media = ref.read(mediaServiceProvider);
  final result = await media.pick(source);
  if (!context.mounted) return result.bytes;
  switch (result.failure) {
    case MediaFailure.denied:
      AppFeedback.show(context, 'Allow camera access to take a photo.');
    case MediaFailure.blocked:
      AppFeedback.show(
        context,
        'Camera access is turned off for ${AppConfig.appName}.',
        action: SnackBarAction(
          label: 'Settings',
          onPressed: media.openSettings,
        ),
      );
    case MediaFailure.unavailable:
      AppFeedback.show(context, 'No camera or gallery is available here.');
    case null:
  }
  return result.bytes;
}
