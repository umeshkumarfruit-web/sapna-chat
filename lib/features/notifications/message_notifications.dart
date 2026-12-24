import 'dart:convert';
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../config/app_config.dart';
import '../../core/config/environment_config.dart';
import '../../core/theme/app_colors.dart';
import 'call_notifications.dart';

/// What the server sends about one new message.
@immutable
class PushMessage {
  const PushMessage({
    required this.chatId,
    required this.sender,
    required this.text,
    required this.sentAt,
    required this.replyKey,
  });

  /// Null when [data] is not about a message.
  static PushMessage? parse(Map<String, dynamic> data) {
    final chatId = data['conversation_id'];
    final replyKey = data['reply_key'];
    if (chatId is! String || replyKey is! String) return null;
    final time = int.tryParse('${data['sent_at']}');
    return PushMessage(
      chatId: chatId,
      sender: data['title'] as String? ?? AppConfig.appName,
      text: data['body'] as String? ?? 'New message',
      sentAt: time == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(time),
      replyKey: replyKey,
    );
  }

  /// Reads what [payload] wrote.
  static PushMessage? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final data = jsonDecode(payload);
      return data is Map<String, dynamic> ? parse(data) : null;
    } on FormatException {
      return null;
    }
  }

  final String chatId;
  final String sender;
  final String text;
  final DateTime sentAt;

  /// Allows answering in this conversation without a session.
  final String replyKey;

  /// Travels with the notification, back to the app.
  String get payload => jsonEncode({
    'conversation_id': chatId,
    'title': sender,
    'body': text,
    'sent_at': '${sentAt.millisecondsSinceEpoch}',
    'reply_key': replyKey,
  });
}

/// Draws the notifications for messages, one per conversation. Works in the
/// app and in the short-lived isolates Android starts while the app is closed,
/// so it uses neither providers nor the session.
abstract final class MessageNotifications {
  /// Android never changes the sound of a channel that exists. A new sound
  /// therefore needs a new name here, and the old one below.
  static const _channel = AndroidNotificationChannel(
    'messages_tone',
    'Messages',
    description: 'New messages from your friends',
    // Shows on top of the screen, with sound.
    importance: Importance.max,
    // Our own, so a phone without a default sound is not silent.
    sound: RawResourceAndroidNotificationSound('message_tone'),
  );
  static const String _oldChannelId = 'messages';
  static const String _replyAction = 'reply';

  /// Conversations differ by tag. The number is the same for all.
  static const int _id = 1;
  static const int _maxLines = 8;
  static const Person _me = Person(key: 'me', name: 'You');

  static final _plugin = FlutterLocalNotificationsPlugin();

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static Future<void> start({
    void Function(String chatId)? onOpened,
    void Function(CallTap tap)? onCall,
  }) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final call = CallNotifications.readTap(response);
        if (call != null) onCall?.call(call);
        final message = PushMessage.fromPayload(response.payload);
        if (message != null) onOpened?.call(message.chatId);
      },
      onDidReceiveBackgroundNotificationResponse: onNotificationReply,
    );
    await _android?.deleteNotificationChannel(channelId: _oldChannelId);
    await _android?.createNotificationChannel(_channel);
    await CallNotifications.createChannel();
  }

  /// The touch that started the app.
  static Future<NotificationResponse?> launchedBy() async {
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch == null || !launch.didNotificationLaunchApp) return null;
    return launch.notificationResponse;
  }

  static Future<void> show(PushMessage message) => _add(
    message,
    Message(
      message.text,
      message.sentAt,
      Person(key: message.chatId, name: message.sender),
    ),
  );

  /// Adds [line] below what the notification of this conversation shows.
  static Future<void> _add(
    PushMessage message,
    Message line, {
    bool silent = false,
  }) async {
    final shown = await _android?.getActiveNotificationMessagingStyle(
      id: _id,
      tag: message.chatId,
    );
    final lines = [...?shown?.messages, line];
    await _plugin.show(
      id: _id,
      title: message.sender,
      body: line.text,
      payload: message.payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: _channel.importance,
          sound: _channel.sound,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          color: AppColors.primary,
          tag: message.chatId,
          silent: silent,
          styleInformation: MessagingStyleInformation(
            _me,
            messages: lines.length > _maxLines
                ? lines.sublist(lines.length - _maxLines)
                : lines,
          ),
          actions: const [
            AndroidNotificationAction(
              _replyAction,
              'Reply',
              semanticAction: SemanticAction.reply,
              allowGeneratedReplies: true,
              // Stays until the answer is really sent.
              cancelNotification: false,
              inputs: [AndroidNotificationActionInput(label: 'Message')],
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> clear(String chatId) =>
      _plugin.cancel(id: _id, tag: chatId);

  static Future<void> clearAll() => _plugin.cancelAll();

  /// Sends what was typed into the notification.
  static Future<void> reply(NotificationResponse response) async {
    final message = PushMessage.fromPayload(response.payload);
    final text = response.input?.trim() ?? '';
    if (response.actionId != _replyAction || message == null) return;
    final isSent =
        text.isNotEmpty && await NotificationReply.send(message.replyKey, text);
    // Android keeps the reply field spinning until the notification changes.
    // Only then can it be taken away.
    await _add(
      message,
      Message(
        isSent ? text : 'Not sent, try again: $text',
        DateTime.now(),
        _me,
      ),
      silent: true,
    );
    if (isSent) await clear(message.chatId);
  }
}

/// Talks to the server without a session, with the key of a notification. A
/// second copy of the session in a background isolate could sign the person
/// out of the app.
abstract final class NotificationReply {
  static const int _maxTries = 3;

  /// Tells the sender that the message is on this phone.
  static Future<bool> delivered(
    String replyKey, {
    http.Client? client,
    String url = EnvironmentConfig.supabaseUrl,
    String key = EnvironmentConfig.supabasePublishableKey,
    Duration pause = const Duration(seconds: 1),
  }) => _post(
    'delivered_from_notification',
    {'reply_key': replyKey},
    client: client,
    url: url,
    key: key,
    pause: pause,
  );

  /// Tells the caller that nobody will answer.
  static Future<bool> decline(
    String callKey, {
    http.Client? client,
    String url = EnvironmentConfig.supabaseUrl,
    String key = EnvironmentConfig.supabasePublishableKey,
    Duration pause = const Duration(seconds: 1),
  }) => _post(
    'decline_from_notification',
    {'call_key': callKey},
    client: client,
    url: url,
    key: key,
    pause: pause,
  );

  static Future<bool> send(
    String replyKey,
    String text, {
    http.Client? client,
    String url = EnvironmentConfig.supabaseUrl,
    String key = EnvironmentConfig.supabasePublishableKey,
    Duration pause = const Duration(seconds: 1),
  }) => _post(
    'reply_from_notification',
    // The same for every try, so the message can never arrive twice.
    {'reply_key': replyKey, 'message_id': const Uuid().v4(), 'content': text},
    client: client,
    url: url,
    key: key,
    pause: pause,
  );

  static Future<bool> _post(
    String function,
    Map<String, String> params, {
    required http.Client? client,
    required String url,
    required String key,
    required Duration pause,
  }) async {
    final connection = client ?? http.Client();
    final body = jsonEncode(params);
    try {
      for (var attempt = 1; ; attempt++) {
        try {
          final response = await connection
              .post(
                Uri.parse('$url/rest/v1/rpc/$function'),
                headers: {'apikey': key, 'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(const Duration(seconds: 5));
          if (response.statusCode < 300) return true;
          // The server said no. Asking again would not change that.
          if (response.statusCode < 500) return false;
        } on Exception catch (error) {
          debugPrint('$function not sent: ${error.runtimeType}');
        }
        if (attempt == _maxTries) return false;
        await Future<void>.delayed(pause);
      }
    } finally {
      if (client == null) connection.close();
    }
  }
}

/// Android calls this, in an isolate of its own, for a message or a call that
/// arrives while the app is closed or in the background.
@pragma('vm:entry-point')
Future<void> onBackgroundPush(RemoteMessage push) async {
  final call = CallPush.parse(push.data);
  if (call != null) {
    await MessageNotifications.start();
    return CallNotifications.show(call);
  }
  final message = PushMessage.parse(push.data);
  if (message == null) return;
  await MessageNotifications.start();
  await MessageNotifications.show(message);
  await NotificationReply.delivered(message.replyKey);
}

/// Android calls this, in an isolate of its own, for an answer typed into a
/// notification, and for a declined call.
@pragma('vm:entry-point')
Future<void> onNotificationReply(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  final call = CallPush.fromPayload(response.payload);
  if (call != null) {
    if (response.actionId == CallNotifications.declineAction) {
      await NotificationReply.decline(call.key);
    }
    return;
  }
  await MessageNotifications.start();
  await MessageNotifications.reply(response);
}
