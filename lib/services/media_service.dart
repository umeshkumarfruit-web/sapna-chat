import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

enum MediaFailure { denied, blocked, unavailable }

/// Either [bytes] or a [failure]. Both are null when the person backed out.
class MediaResult {
  const MediaResult({this.bytes, this.failure});

  final Uint8List? bytes;
  final MediaFailure? failure;
}

/// Picks photos on the device. Nothing is uploaded.
class MediaService {
  MediaService([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static bool get _asksForCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<MediaResult> pick(ImageSource source) async {
    try {
      if (source == ImageSource.camera && _asksForCamera) {
        final status = await Permission.camera.request();
        if (status.isPermanentlyDenied || status.isRestricted) {
          return const MediaResult(failure: MediaFailure.blocked);
        }
        if (!status.isGranted) {
          return const MediaResult(failure: MediaFailure.denied);
        }
      }
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      return MediaResult(bytes: await file?.readAsBytes());
    } on PlatformException {
      return const MediaResult(failure: MediaFailure.unavailable);
    } on StateError {
      // Desktop builds have no camera delegate.
      return const MediaResult(failure: MediaFailure.unavailable);
    }
  }

  /// Several photos, or none when the person backed out.
  Future<List<XFile>> pickPhotos() => _files(
    () => _picker.pickMultiImage(maxWidth: 1600, imageQuality: 85, limit: 10),
  );

  Future<List<XFile>> pickVideo() => _files(
    () async => [?await _picker.pickVideo(source: ImageSource.gallery)],
  );

  /// Only files whose names end in one of [extensions].
  Future<List<XFile>> pickDocuments(List<String> extensions) =>
      _files(() async {
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: extensions,
        );
        return [for (final file in files) file.xFile];
      });

  Future<List<XFile>> _files(Future<List<XFile>> Function() pick) async {
    try {
      return await pick();
    } on PlatformException {
      return const [];
    }
  }

  Future<void> openSettings() async {
    await openAppSettings();
  }
}
