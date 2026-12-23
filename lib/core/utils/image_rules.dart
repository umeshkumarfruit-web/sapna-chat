import 'dart:typed_data';

import '../config/supabase_config.dart';
import '../errors/app_exceptions.dart';

/// The image types the avatars bucket accepts.
enum ImageKind {
  jpeg('jpg', 'image/jpeg'),
  png('png', 'image/png'),
  webp('webp', 'image/webp');

  const ImageKind(this.extension, this.mimeType);
  final String extension;
  final String mimeType;
}

abstract final class ImageRules {
  /// Reads the type from the file's first bytes, because a name can lie.
  static ImageKind? detect(Uint8List bytes) {
    bool has(int at, List<int> signature) =>
        bytes.length >= at + signature.length &&
        [
          for (var i = 0; i < signature.length; i++)
            bytes[at + i] == signature[i],
        ].every((same) => same);
    if (has(0, const [0xFF, 0xD8, 0xFF])) return ImageKind.jpeg;
    if (has(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return ImageKind.png;
    }
    if (has(0, 'RIFF'.codeUnits) && has(8, 'WEBP'.codeUnits)) {
      return ImageKind.webp;
    }
    return null;
  }

  /// Throws when the bucket would refuse [bytes].
  static ImageKind requireAvatar(Uint8List bytes) {
    final kind = detect(bytes);
    if (kind == null) throw const AppException(AppErrorType.imageInvalid);
    if (bytes.length > SupabaseConfig.maxAvatarBytes) {
      throw const AppException(AppErrorType.imageTooLarge);
    }
    return kind;
  }
}
