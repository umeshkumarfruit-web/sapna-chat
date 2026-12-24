import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import '../../../services/supabase_service.dart';

abstract interface class ChatMediaRepository {
  /// Safe to repeat: a file that is already there counts as uploaded.
  Future<void> upload(String path, MessageMedia media);

  /// Takes back an upload that never became a message.
  Future<void> discard(String path);

  /// A link that works for [linkLife]. With [downloadName] a browser saves the
  /// file instead of showing it.
  Future<String> link(String path, {String? downloadName});

  static const Duration linkLife = Duration(minutes: 15);
}

final chatMediaRepositoryProvider = Provider<ChatMediaRepository>(
  (ref) => SupabaseChatMediaRepository(ref.watch(supabaseClientProvider)),
);

/// A fresh link for a file. Asked again before the old one runs out.
final mediaLinkProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  path,
) async {
  final link = await ref.watch(chatMediaRepositoryProvider).link(path);
  keepWhileLinkWorks(ref);
  return link;
}, retry: (_, _) => null);

/// Keeps the link of a provider until shortly before it runs out.
void keepWhileLinkWorks(Ref ref) {
  final keep = ref.keepAlive();
  final timer = Timer(
    ChatMediaRepository.linkLife - const Duration(minutes: 3),
    () {
      keep.close();
      ref.invalidateSelf();
    },
  );
  ref.onDispose(timer.cancel);
}

class SupabaseChatMediaRepository implements ChatMediaRepository {
  const SupabaseChatMediaRepository(this._client);

  static const String bucket = 'chat-media';

  final SupabaseClient _client;

  StorageFileApi get _files => _client.storage.from(bucket);

  @override
  Future<void> upload(String path, MessageMedia media) =>
      guardRequest(() async {
        try {
          await _files.uploadBinary(
            path,
            media.bytes!,
            fileOptions: FileOptions(contentType: media.mimeType),
          );
        } on StorageException catch (error) {
          // The answer to an earlier try was lost, but the file arrived.
          if (error.statusCode != '409' && error.error != 'Duplicate') rethrow;
        }
      }, timeout: const Duration(minutes: 5));

  @override
  Future<void> discard(String path) =>
      guardRequest(() => _files.remove([path]));

  @override
  Future<String> link(String path, {String? downloadName}) => guardRequest(
    () => _files.createSignedUrl(
      path,
      ChatMediaRepository.linkLife.inSeconds,
      download: downloadName == null
          ? null
          : DownloadBehavior.named(downloadName),
    ),
  );
}
