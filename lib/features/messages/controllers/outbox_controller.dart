import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import '../../../models/story_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../media_sharing/data/chat_media_repository.dart';
import '../../media_sharing/data/media_rules.dart';
import '../data/message_repository.dart';

/// Messages of mine that the server has just confirmed.
final savedMessagesProvider = Provider<StreamController<MessageModel>>((ref) {
  final saved = StreamController<MessageModel>.broadcast(sync: true);
  ref.onDispose(saved.close);
  return saved;
});

/// Messages on their way, by conversation. They live here and not in the
/// conversation, so leaving the screen does not stop them. Closing the app does.
final outboxProvider =
    NotifierProvider<OutboxController, Map<String, List<MessageModel>>>(
      OutboxController.new,
    );

class OutboxController extends Notifier<Map<String, List<MessageModel>>> {
  /// Waiting times between tries while the connection is away.
  static const List<int> _waits = [1, 2, 4, 8, 15];

  final Set<String> _working = {};
  final Set<String> _temporary = {};
  final Set<Completer<void>> _pauses = {};
  int _session = 0;

  @override
  Map<String, List<MessageModel>> build() {
    ref.watch(userIdProvider);
    _session++;
    _working.clear();
    _temporary.clear();
    final inbox = ref.watch(inboxProvider).listen((chatId) {
      if (chatId == null) _onReconnected();
    });
    ref.onDispose(() {
      _session++;
      _wake();
      unawaited(inbox.cancel());
    });
    return const {};
  }

  /// With [story], the message answers that story.
  void sendText(
    String chatId,
    String text, {
    MessageModel? replyTo,
    StoryModel? story,
  }) => _add(
    chatId,
    MessageType.text,
    text: text,
    replyTo: replyTo,
    story: story,
  );

  void sendMedia(
    String chatId,
    MessageType type,
    MessageMedia media, {
    String caption = '',
    MessageModel? replyTo,
  }) => _add(chatId, type, text: caption, media: media, replyTo: replyTo);

  void _add(
    String chatId,
    MessageType type, {
    String text = '',
    MessageMedia? media,
    MessageModel? replyTo,
    StoryModel? story,
  }) {
    final me = ref.read(userIdProvider);
    if (me == null) return;
    final id = const Uuid().v4();
    final message = MessageModel(
      id: id,
      conversationId: chatId,
      senderId: me,
      sentAt: DateTime.now(),
      type: type,
      text: text.trim(),
      reply: replyTo == null ? null : ReplyPreview.of(replyTo),
      storyReply: story == null ? null : StoryQuote(story),
      media: media == null
          ? null
          : MessageMedia(
              path: '$chatId/$me/$id.${MediaRules.extensionFor(media)}',
              mimeType: media.mimeType,
              sizeBytes: media.sizeBytes,
              fileName: media.fileName,
              width: media.width,
              height: media.height,
              duration: media.duration,
              waveform: media.waveform,
              bytes: media.bytes,
            ),
    );
    _change(chatId, (list) => [...list, message]);
    unawaited(_work(chatId));
  }

  void retry(MessageModel message) {
    _temporary.remove(message.id);
    _replace(message.copyWith(hasFailed: false));
    unawaited(_work(message.conversationId));
  }

  /// Gives up on a message that failed, and takes back its upload.
  void discard(MessageModel message) {
    _remove(message);
    final path = message.media?.path;
    if (path != null) unawaited(_discardFile(path));
  }

  Future<void> _discardFile(String path) async {
    try {
      await ref.read(chatMediaRepositoryProvider).discard(path);
    } on AppException catch (error) {
      // The server lists files without a message for later cleaning.
      debugPrint('Upload not discarded: ${error.type.name}');
    }
  }

  void _onReconnected() {
    _wake();
    for (final message in state.values.expand((list) => list).toList()) {
      if (message.hasFailed && _temporary.contains(message.id)) retry(message);
    }
  }

  /// Sends the messages of one conversation, one after the other, in order.
  Future<void> _work(String chatId) async {
    if (!_working.add(chatId)) return;
    final session = _session;
    while (true) {
      final next = state[chatId]?.where((m) => !m.hasFailed).firstOrNull;
      if (next == null) break;
      await _deliver(next, session);
      if (!ref.mounted || session != _session) return;
    }
    _working.remove(chatId);
  }

  Future<void> _deliver(MessageModel message, int session) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final media = message.media;
        if (media != null) {
          await ref.read(chatMediaRepositoryProvider).upload(media.path, media);
          if (!ref.mounted || session != _session) return;
        }
        final saved = await ref.read(messageRepositoryProvider).send(message);
        if (!ref.mounted || session != _session) return;
        // The conversation takes the message over before it leaves here, so it
        // never disappears in between.
        ref.read(savedMessagesProvider).add(saved);
        ref.read(chatsProvider.notifier).showLast(saved);
        _remove(message);
        return;
      } on AppException catch (error) {
        if (!ref.mounted || session != _session) return;
        if (error.isTemporary && attempt < _waits.length) {
          await _pause(Duration(seconds: _waits[attempt]));
          if (!ref.mounted || session != _session) return;
          continue;
        }
        if (error.isTemporary) _temporary.add(message.id);
        _replace(message.copyWith(hasFailed: true, failure: error.message));
        return;
      }
    }
  }

  Future<void> _pause(Duration time) async {
    final pause = Completer<void>();
    _pauses.add(pause);
    final timer = Timer(time, () {
      if (!pause.isCompleted) pause.complete();
    });
    await pause.future;
    timer.cancel();
    _pauses.remove(pause);
  }

  void _wake() {
    for (final pause in _pauses) {
      if (!pause.isCompleted) pause.complete();
    }
  }

  void _change(
    String chatId,
    List<MessageModel> Function(List<MessageModel> list) change,
  ) => state = {...state, chatId: change(state[chatId] ?? const [])};

  void _replace(MessageModel message) => _change(
    message.conversationId,
    (list) => [for (final m in list) m.id == message.id ? message : m],
  );

  void _remove(MessageModel message) => _change(
    message.conversationId,
    (list) => [
      for (final m in list)
        if (m.id != message.id) m,
    ],
  );
}
