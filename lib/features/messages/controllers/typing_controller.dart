import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/user_settings_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../settings/providers/user_settings_provider.dart';
import '../data/message_repository.dart';

/// Whether the other person is typing right now. The channel is open only
/// while the conversation is on screen and both people may write.
final typingProvider = NotifierProvider.autoDispose
    .family<TypingController, bool, String>(TypingController.new);

class TypingController extends Notifier<bool> {
  TypingController(this.chatId);

  /// A signal is repeated this often while someone keeps typing ...
  static const Duration _repeat = Duration(seconds: 3);

  /// ... and forgotten after this long, in case "stopped" never arrives.
  static const Duration _forget = Duration(seconds: 6);

  final String chatId;
  TypingLink? _link;
  Timer? _timeout;
  DateTime? _lastSent;

  @override
  bool build() {
    final canWrite = ref.watch(
      chatProvider(chatId).select((chat) => chat?.canWrite ?? false),
    );
    if (!canWrite || ref.watch(userIdProvider) == null) return false;
    final link = ref.watch(messageRepositoryProvider).typing(chatId);
    _link = link;
    final peer = link.peer.listen((typing) {
      _timeout?.cancel();
      state = typing;
      if (typing) _timeout = Timer(_forget, () => state = false);
    });
    ref.onDispose(() {
      _timeout?.cancel();
      if (_lastSent != null) link.send(typing: false);
      _lastSent = null;
      _link = null;
      unawaited(peer.cancel());
      unawaited(link.close());
    });
    return false;
  }

  /// People who hide when they are online do not show that they type.
  bool get _isPrivate =>
      ref.read(userSettingsProvider).value?.lastSeen == Audience.nobody;

  void typed() {
    final last = _lastSent;
    final now = DateTime.now();
    if (_isPrivate || (last != null && now.difference(last) < _repeat)) return;
    _lastSent = now;
    _link?.send(typing: true);
  }

  void stopped() {
    if (_lastSent == null) return;
    _lastSent = null;
    _link?.send(typing: false);
  }
}
