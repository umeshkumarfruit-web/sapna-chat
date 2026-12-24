import 'dart:async';

import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/notifications/message_notifications.dart';
import 'package:sapna_chat/features/notifications/push_service.dart';

class FakePush implements PushService {
  /// What the app asked for, in order.
  final List<String> log = [];
  final tokensOut = StreamController<String>.broadcast();
  final receivedOut = StreamController<PushMessage>.broadcast();
  final openedOut = StreamController<String>.broadcast();
  String? launchChat;

  @override
  Future<String?> enable() async {
    log.add('enabled');
    return 'device-1';
  }

  @override
  Stream<String> get tokens => tokensOut.stream;
  @override
  Stream<PushMessage> get received => receivedOut.stream;
  @override
  Stream<String> get opened => openedOut.stream;
  @override
  Future<String?> launchedFrom() => Future.delayed(
    // Android takes a moment to answer.
    const Duration(milliseconds: 50),
    () => launchChat,
  );
  @override
  Future<void> show(PushMessage message) async =>
      log.add('show ${message.chatId}');
  @override
  Future<void> clear(String chatId) async => log.add('clear $chatId');
  @override
  Future<void> disable() async => log.add('disabled');
}

class FakePushTokens implements PushTokenRepository {
  final List<String> log = [];
  bool isBroken = false;

  void _add(String entry) {
    if (isBroken) throw const AppException(AppErrorType.network);
    log.add(entry);
  }

  @override
  Future<void> register(String token, String platform) async => _add('+$token');
  @override
  Future<void> remove(String token) async => _add('-$token');
}
