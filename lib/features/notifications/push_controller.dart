import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/app_router.dart';
import '../../core/router/app_routes.dart';
import '../../core/router/auth_redirect.dart';
import '../../core/router/router_gate.dart';
import '../authentication/providers/auth_provider.dart';
import '../calls/controllers/call_controller.dart';
import 'call_notifications.dart';
import 'push_service.dart';

/// Connects push messages with the session and the screens. Runs for as long
/// as the app does.
final pushProvider = NotifierProvider<PushController, void>(PushController.new);

class PushController extends Notifier<void> {
  /// One change after the other: signing out and in again must not overlap.
  Future<void> _work = Future.value();
  String? _token;
  String? _openChat;

  PushService get _push => ref.read(pushServiceProvider);

  CallController get _calls => ref.read(callProvider.notifier);

  @override
  void build() {
    final push = ref.watch(pushServiceProvider);
    final router = ref.watch(routerProvider);

    final subscriptions = [
      push.tokens.listen((token) => _run(() => _register(token))),
      push.opened.listen(_open),
      push.received.listen((message) {
        if (_isReading(message.chatId)) return;
        unawaited(push.show(message));
      }),
      push.calls.listen(_calls.pushed),
      push.openedCalls.listen(_openCall),
    ];
    final lifecycle = AppLifecycleListener(onResume: _clearOpenChat);
    router.routerDelegate.addListener(_routeChanged);
    ref
      ..onDispose(() {
        router.routerDelegate.removeListener(_routeChanged);
        lifecycle.dispose();
        for (final s in subscriptions) {
          unawaited(s.cancel());
        }
      })
      // Waits for a finished profile, so nobody is asked for permission in
      // the middle of signing up.
      ..listen(sessionStageProvider, fireImmediately: true, (_, stage) {
        if (stage == SessionStage.ready) _run(_enable);
      })
      // Also when the session ended by itself.
      ..listen(userIdProvider, (before, now) {
        if (before != null && now == null) _run(_disable);
      });

    unawaited(
      push.launchedFrom().then((chatId) {
        if (chatId != null && ref.mounted) _open(chatId);
      }),
    );
    unawaited(
      push.launchedCall().then((tap) {
        if (tap != null && ref.mounted) _openCall(tap);
      }),
    );
  }

  /// Before signing out, while the server still accepts this session.
  Future<void> leave() => _run(() async {
    final token = _token;
    if (token == null) return;
    await ref.read(pushTokenRepositoryProvider).remove(token);
    _token = null;
  });

  Future<void> _run(Future<void> Function() action) =>
      _work = _work.then((_) async {
        if (!ref.mounted) return;
        try {
          await action();
        } on Object catch (error) {
          // Notifications must never stand in the way of anything else.
          debugPrint('Push not updated: ${error.runtimeType}');
        }
      });

  Future<void> _enable() async {
    if (_token != null) return;
    final token = await _push.enable();
    if (token != null) await _register(token);
  }

  Future<void> _register(String token) async {
    if (!ref.mounted || ref.read(userIdProvider) == null) return;
    await ref.read(pushTokenRepositoryProvider).register(token, 'android');
    _token = token;
  }

  Future<void> _disable() async {
    _token = null;
    await _push.disable();
  }

  void _openCall(CallTap tap) =>
      unawaited(_calls.open(tap.callId, answer: tap.isAnswer));

  void _open(String chatId) =>
      ref.read(routerProvider).go(AppRoutes.chat(chatId));

  bool _isReading(String chatId) =>
      _openChat == chatId &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _routeChanged() {
    final matches = ref
        .read(routerProvider)
        .routerDelegate
        .currentConfiguration;
    final path = matches.uri.pathSegments;
    final chatId = path.length > 1 && '/${path.first}' == AppRoutes.chats
        ? path[1]
        : null;
    if (chatId == _openChat) return;
    _openChat = chatId;
    _clearOpenChat();
  }

  /// Whoever reads a conversation no longer needs its notification.
  void _clearOpenChat() {
    final chatId = _openChat;
    if (chatId != null) unawaited(_push.clear(chatId));
  }
}
