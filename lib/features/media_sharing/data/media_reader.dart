import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import 'media_rules.dart';

final mediaReaderProvider = Provider<MediaReader>((ref) => const MediaReader());

/// Checks picked files and reads what the other person should know about them
/// before they load: size in pixels and length.
class MediaReader {
  const MediaReader();

  /// Throws when the file cannot be sent as [type].
  Future<MessageMedia> read(MessageType type, XFile file) async {
    if (await file.length() > MediaRules.maxBytes) {
      throw const AppException(AppErrorType.fileTooLarge);
    }
    final bytes = await file.readAsBytes();
    final media = await readBytes(type, bytes, fileName: file.name);
    if (type != MessageType.video) return media;
    final (size, length) = await _video(file.path);
    return MessageMedia(
      path: '',
      mimeType: media.mimeType,
      sizeBytes: media.sizeBytes,
      fileName: media.fileName,
      width: size?.width.round(),
      height: size?.height.round(),
      duration: length,
      bytes: bytes,
    );
  }

  Future<MessageMedia> readBytes(
    MessageType type,
    Uint8List bytes, {
    String fileName = '',
  }) async {
    final mime = MediaRules.requireMime(type, bytes, fileName: fileName);
    final size = type == MessageType.image ? await _image(bytes) : null;
    return MessageMedia(
      path: '',
      mimeType: mime,
      sizeBytes: bytes.length,
      fileName: fileName.isEmpty
          ? '${type.name}.${mime.split('/').last}'
          : fileName,
      width: size?.width.round(),
      height: size?.height.round(),
      bytes: bytes,
    );
  }

  Future<ui.Size?> _image(Uint8List bytes) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final image = await ui.ImageDescriptor.encoded(buffer);
      final size = ui.Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      buffer.dispose();
      return size;
    } on Object {
      throw const AppException(AppErrorType.fileInvalid);
    }
  }

  /// Nothing when this device cannot play the file. It can still be sent.
  Future<(ui.Size?, Duration?)> _video(String path) async {
    final player = VideoPlayerController.networkUrl(
      kIsWeb ? Uri.parse(path) : Uri.file(path),
    );
    try {
      await player.initialize().timeout(const Duration(seconds: 8));
      final size = player.value.size;
      return (size.isEmpty ? null : size, player.value.duration);
    } on Object {
      return (null, null);
    } finally {
      await player.dispose();
    }
  }
}
