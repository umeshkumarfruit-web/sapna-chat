import 'dart:async';

import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_exceptions.dart';
import '../../services/supabase_service.dart';
import 'call_notifications.dart';
import 'message_notifications.dart';

/// Push messages on this device. Tests, and builds without Firebase, use
/// [NoPushService].
abstract interface class PushService {
  /// Asks for permission if needed. The address of this device, or null when
  /// push is not available.
  Future<String?> enable();

  /// New addresses. Firebase replaces them now and then.
  Stream<String> get tokens;

  /// Messages that arrive while the app is on the screen. Otherwise the
  /// notification appears without the app's help.
  Stream<PushMessage> get received;

  /// The id of the conversation whose notification was tapped.
  Stream<String> get opened;

  /// The same, for the tap that started the app.
  Future<String?> launchedFrom();

  Future<void> show(PushMessage message);

  /// Whether a call rings through a notification while the app is not on the
  /// screen. The app itself then stays quiet.
  bool get ringsCalls;

  /// News about calls that arrives while the app is on the screen.
  Stream<CallPush> get calls;

  /// Calls that were opened from their notification.
  Stream<CallTap> get openedCalls;

  /// The same, for the one that started the app.
  Future<CallTap?> launchedCall();

  /// Stops the ringing of one call.
  Future<void> clearCall(String callId);

  /// Takes away the notification of one conversation.
  Future<void> clear(String chatId);

  /// Stops push on this device and takes away every notification.
  Future<void> disable();
}

class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<String?> enable() async => null;
  @override
  Stream<String> get tokens => const Stream.empty();
  @override
  Stream<PushMessage> get received => const Stream.empty();
  @override
  Stream<String> get opened => const Stream.empty();
  @override
  Future<String?> launchedFrom() async => null;
  @override
  Future<void> show(PushMessage message) async {}
  @override
  bool get ringsCalls => false;
  @override
  Stream<CallPush> get calls => const Stream.empty();
  @override
  Stream<CallTap> get openedCalls => const Stream.empty();
  @override
  Future<CallTap?> launchedCall() async => null;
  @override
  Future<void> clearCall(String callId) async {}
  @override
  Future<void> clear(String chatId) async {}
  @override
  Future<void> disable() async {}
}

/// Firebase Cloud Messaging on Android.
class FirebasePushService implements PushService {
  FirebasePushService._();

  final _opened = StreamController<String>.broadcast();
  final _openedCalls = StreamController<CallTap>.broadcast();

  @override
  bool ringsCalls = false;

  /// Needs android/app/google-services.json. Without it, the app runs without
  /// notifications.
  static Future<PushService> start() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const NoPushService();
    }
    try {
      await Firebase.initializeApp();
      final service = FirebasePushService._();
      FirebaseMessaging.onBackgroundMessage(onBackgroundPush);
      await MessageNotifications.start(
        onOpened: service._opened.add,
        onCall: service._openedCalls.add,
      );
      return service;
    } on Object catch (error) {
      debugPrint('Notifications are off: ${error.runtimeType}');
      return const NoPushService();
    }
  }

  @override
  Future<String?> enable() async {
    // Kept even without permission: it can be given later in the settings of
    // the phone, and Android hides the notifications until then.
    final answer = await FirebaseMessaging.instance.requestPermission();
    ringsCalls = answer.authorizationStatus == AuthorizationStatus.authorized;
    await FirebaseMessaging.instance.register();
    unawaited(_askForCalls());
    return FirebaseInstallations.instance.getId();
  }

  /// Asked for early: on a locked phone, nobody could see the question when a
  /// call is answered. Bluetooth is for sound through buds.
  static Future<void> _askForCalls() async {
    try {
      await [Permission.microphone, Permission.bluetoothConnect].request();
    } on Exception catch (error) {
      debugPrint('Not asked: ${error.runtimeType}');
    }
  }

  @override
  Stream<String> get tokens => FirebaseMessaging.instance.onRegistered;

  @override
  Stream<PushMessage> get received => FirebaseMessaging.onMessage
      .map((push) => PushMessage.parse(push.data))
      .where((message) => message != null)
      .cast<PushMessage>();

  @override
  Stream<String> get opened => _opened.stream;

  @override
  Future<String?> launchedFrom() async => PushMessage.fromPayload(
    (await MessageNotifications.launchedBy())?.payload,
  )?.chatId;

  @override
  Stream<CallPush> get calls => FirebaseMessaging.onMessage
      .map((push) => CallPush.parse(push.data))
      .where((call) => call != null)
      .cast<CallPush>();

  @override
  Stream<CallTap> get openedCalls => _openedCalls.stream;

  @override
  Future<CallTap?> launchedCall() async =>
      CallNotifications.readTap(await MessageNotifications.launchedBy());

  @override
  Future<void> clearCall(String callId) => CallNotifications.clear(callId);

  @override
  Future<void> show(PushMessage message) => MessageNotifications.show(message);

  @override
  Future<void> clear(String chatId) => MessageNotifications.clear(chatId);

  @override
  Future<void> disable() async {
    await MessageNotifications.clearAll();
    await FirebaseMessaging.instance.unregister();
  }
}

/// Set once in `main`.
final pushServiceProvider = Provider<PushService>(
  (ref) => const NoPushService(),
);

/// Stores device addresses for the server that sends notifications.
abstract interface class PushTokenRepository {
  Future<void> register(String token, String platform);
  Future<void> remove(String token);
}

class SupabasePushTokenRepository implements PushTokenRepository {
  const SupabasePushTokenRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> register(String token, String platform) => guardRequest(
    () => _client.rpc<void>(
      'register_push_token',
      params: {'token': token, 'platform': platform},
    ),
  );

  @override
  Future<void> remove(String token) => guardRequest(
    () => _client.rpc<void>('remove_push_token', params: {'token': token}),
  );
}

final pushTokenRepositoryProvider = Provider<PushTokenRepository>(
  (ref) => SupabasePushTokenRepository(ref.watch(supabaseClientProvider)),
);
