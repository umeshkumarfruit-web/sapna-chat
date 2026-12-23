import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/helpers/app_feedback.dart';
import '../../providers/app_providers.dart';
import '../../services/media_service.dart';
import 'action_sheet.dart';

/// Asks for camera or gallery, then returns the chosen photo.
Future<Uint8List?> choosePhoto(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Add a photo',
}) async {
  final source = await showActionSheet<ImageSource>(
    context,
    title: title,
    actions: const [
      SheetAction(
        icon: Icons.photo_camera_outlined,
        label: 'Take a photo',
        value: ImageSource.camera,
      ),
      SheetAction(
        icon: Icons.photo_library_outlined,
        label: 'Choose from gallery',
        value: ImageSource.gallery,
      ),
    ],
  );
  if (source == null || !context.mounted) return null;
  return pickPhoto(context, ref, source);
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
        'Camera access is turned off for Sapna Chat.',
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
