import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/utils/image_rules.dart';
import '../../../models/story_model.dart';
import '../../../services/supabase_service.dart';
import '../../chats/data/chat_repository.dart';
import '../../media_sharing/data/chat_media_repository.dart';

abstract interface class StoryRepository {
  /// My current stories and those of my friends, one group per person.
  Future<List<StoryGroup>> fetchAll();

  /// One story, in a group of its own. Null when it has ended.
  Future<StoryGroup?> fetch(String storyId);

  /// Safe to repeat with the same [id]. With a [photo], [text] is its caption.
  Future<void> post(
    String id, {
    required String userId,
    String text = '',
    int gradient = 0,
    Uint8List? photo,
  });

  Future<void> remove(StoryModel story);
  Future<void> markSeen(String storyId);
  Future<void> like(String storyId, {required bool liked});

  /// A link to a photo that works for [ChatMediaRepository.linkLife].
  Future<String> link(String path);

  /// Fires when any story I can see changes, and after every (re)connect.
  Stream<void> changes(String userId);
}

final storyRepositoryProvider = Provider<StoryRepository>(
  (ref) => SupabaseStoryRepository(ref.watch(supabaseClientProvider)),
);

final storyLinkProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  path,
) async {
  final link = await ref.watch(storyRepositoryProvider).link(path);
  keepWhileLinkWorks(ref);
  return link;
}, retry: (_, _) => null);

class SupabaseStoryRepository implements StoryRepository {
  const SupabaseStoryRepository(this._client);

  final SupabaseClient _client;

  StorageFileApi get _files => _client.storage.from('stories');

  StoryGroup _group(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return StoryGroup(
      user: readPeer(_client, user['id'] as String, user),
      stories: [
        for (final row in json['stories'] as List<dynamic>)
          _story(row as Map<String, dynamic>),
      ],
    );
  }

  StoryModel _story(Map<String, dynamic> json) => StoryModel.fromJson(
    json,
    viewers: [
      for (final row in json['viewers'] as List<dynamic>? ?? const [])
        _viewer(row as Map<String, dynamic>),
    ],
  );

  StoryViewer _viewer(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return StoryViewer(
      user: readPeer(_client, user['id'] as String, user),
      viewedAt: DateTime.parse(json['viewed_at'] as String).toLocal(),
      hasLiked: json['liked'] == true,
    );
  }

  @override
  Future<List<StoryGroup>> fetchAll() => guardRequest(() async {
    final rows = await _client.rpc<List<dynamic>>('get_stories');
    return [
      for (final row in rows)
        // Someone who can no longer be named has nothing to show.
        if ((row as Map<String, dynamic>)['user'] != null) _group(row),
    ];
  });

  @override
  Future<StoryGroup?> fetch(String storyId) async {
    if (!uuidPattern.hasMatch(storyId)) return null;
    return guardRequest(() async {
      final row = await _client.rpc<Map<String, dynamic>?>(
        'get_story',
        params: {'story_id': storyId},
      );
      return row == null || row['user'] == null ? null : _group(row);
    });
  }

  @override
  Future<void> post(
    String id, {
    required String userId,
    String text = '',
    int gradient = 0,
    Uint8List? photo,
  }) async {
    ImageKind? kind;
    if (photo != null) {
      final type = kind = ImageRules.requireAvatar(photo);
      await guardRequest(() async {
        try {
          await _files.uploadBinary(
            '$userId/$id.${type.extension}',
            photo,
            fileOptions: FileOptions(contentType: type.mimeType),
          );
        } on StorageException catch (error) {
          // The answer to an earlier try was lost, but the file arrived.
          if (error.statusCode != '409' && error.error != 'Duplicate') rethrow;
        }
      }, timeout: const Duration(minutes: 2));
    }
    await guardRequest(
      () => _client.rpc<void>(
        'post_story',
        params: {
          'story_id': id,
          'content': text,
          'gradient': gradient,
          'extension': kind?.extension,
        },
      ),
    );
  }

  @override
  Future<void> remove(StoryModel story) async {
    await guardRequest(
      () => _client.rpc<void>('delete_story', params: {'story_id': story.id}),
    );
    final path = story.path;
    if (path == null) return;
    try {
      await guardRequest(() => _files.remove([path]));
    } on AppException catch (error) {
      // Nobody can open it any more. The server lists it for later cleaning.
      debugPrint('Story photo not deleted: ${error.type.name}');
    }
  }

  @override
  Future<void> markSeen(String storyId) => guardRequest(
    () => _client.rpc<void>('view_story', params: {'story_id': storyId}),
  );

  @override
  Future<void> like(String storyId, {required bool liked}) => guardRequest(
    () => _client.rpc<void>(
      'like_story',
      params: {'story_id': storyId, 'liked': liked},
    ),
  );

  @override
  Future<String> link(String path) => guardRequest(
    () => _files.createSignedUrl(path, ChatMediaRepository.linkLife.inSeconds),
  );

  @override
  Stream<void> changes(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<void> controller;
    void emit() {
      if (!controller.isClosed) controller.add(null);
    }

    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel(
              'stories:$userId',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(event: 'changed', callback: (_) => emit())
            .subscribe((status, _) {
              if (status == RealtimeSubscribeStatus.subscribed) emit();
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }
}
