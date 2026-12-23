import 'dart:convert';
import 'dart:typed_data';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/utils/image_rules.dart';
import '../../../models/message_model.dart';

/// Which files can be sent. The `chat-media` bucket checks type and size again.
abstract final class MediaRules {
  static const int maxBytes = 25 * 1024 * 1024;

  static const Map<String, String> documents = {
    'pdf': 'application/pdf',
    'txt': 'text/plain',
    'csv': 'text/csv',
    'zip': 'application/zip',
    'doc': 'application/msword',
    'xls': 'application/vnd.ms-excel',
    'ppt': 'application/vnd.ms-powerpoint',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  };

  static const Map<String, String> _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'video/mp4': 'mp4',
    'video/webm': 'webm',
    'video/quicktime': 'mov',
    'audio/mp4': 'm4a',
    'audio/webm': 'weba',
    'audio/ogg': 'ogg',
    'audio/wav': 'wav',
  };

  static String extensionFor(MessageMedia media) =>
      _extensions[media.mimeType] ??
      documents.entries.firstWhere((e) => e.value == media.mimeType).key;

  static bool _has(Uint8List bytes, int at, List<int> signature) {
    if (bytes.length < at + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[at + i] != signature[i]) return false;
    }
    return true;
  }

  /// Reads the type from the content, because a name can lie. Throws when the
  /// file cannot be sent as [type].
  static String requireMime(
    MessageType type,
    Uint8List bytes, {
    String fileName = '',
  }) {
    if (bytes.isEmpty) throw const AppException(AppErrorType.fileInvalid);
    if (bytes.length > maxBytes) {
      throw const AppException(AppErrorType.fileTooLarge);
    }
    final mime = switch (type) {
      MessageType.image => ImageRules.detect(bytes)?.mimeType,
      MessageType.video =>
        _has(bytes, 4, ascii.encode('ftypqt'))
            ? 'video/quicktime'
            : _has(bytes, 4, ascii.encode('ftyp'))
            ? 'video/mp4'
            : _has(bytes, 0, const [0x1A, 0x45, 0xDF, 0xA3])
            ? 'video/webm'
            : null,
      MessageType.voice =>
        _has(bytes, 4, ascii.encode('ftyp'))
            ? 'audio/mp4'
            : _has(bytes, 0, const [0x1A, 0x45, 0xDF, 0xA3])
            ? 'audio/webm'
            : _has(bytes, 0, ascii.encode('OggS'))
            ? 'audio/ogg'
            : _has(bytes, 0, ascii.encode('RIFF'))
            ? 'audio/wav'
            : null,
      MessageType.document => _document(bytes, fileName),
      MessageType.text || MessageType.system => null,
    };
    if (mime == null) throw const AppException(AppErrorType.fileInvalid);
    return mime;
  }

  static String? _document(Uint8List bytes, String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    final matches = switch (extension) {
      'pdf' => _has(bytes, 0, ascii.encode('%PDF')),
      'zip' || 'docx' || 'xlsx' || 'pptx' => _has(bytes, 0, const [0x50, 0x4B]),
      'doc' || 'xls' || 'ppt' => _has(bytes, 0, const [0xD0, 0xCF, 0x11, 0xE0]),
      // Text has no signature, but it never contains zero bytes.
      'txt' || 'csv' => !bytes.contains(0),
      _ => false,
    };
    return matches ? documents[extension] : null;
  }
}
