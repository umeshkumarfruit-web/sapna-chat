import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../config/app_config.dart';
import '../../core/theme/app_colors.dart';

/// What the server sends when a call starts or stops ringing.
@immutable
class CallPush {
  const CallPush({
    required this.callId,
    this.caller = '',
    this.isVideo = false,
    this.isOver = false,
    this.key = '',
    required this.sentAt,
  });

  /// Null when [data] is not about a call.
  static CallPush? parse(Map<String, dynamic> data) {
    final callId = data['call_id'];
    if (callId is! String) return null;
    final time = int.tryParse('${data['sent_at']}');
    return CallPush(
      callId: callId,
      caller: data['title'] as String? ?? AppConfig.appName,
      isVideo: data['call_type'] == 'video',
      isOver: data['ended'] == 'true',
      key: data['call_key'] as String? ?? '',
      sentAt: time == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(time),
    );
  }

  /// Reads what [payload] wrote.
  static CallPush? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final data = jsonDecode(payload);
      return data is Map<String, dynamic> ? parse(data) : null;
    } on FormatException {
      return null;
    }
  }

  final String callId;
  final String caller;
  final bool isVideo;

  /// Answered, declined or given up.
  final bool isOver;

  /// Allows declining this call without a session.
  final String key;
  final DateTime sentAt;

  /// `MainActivity` looks for `call_id` in it.
  String get payload => jsonEncode({
    'call_id': callId,
    'title': caller,
    'call_type': isVideo ? 'video' : 'audio',
    'sent_at': '${sentAt.millisecondsSinceEpoch}',
    'call_key': key,
  });
}

/// A touch on the notification of a call, or Android opening the app for it.
typedef CallTap = ({String callId, bool isAnswer});

/// Rings while the app is closed or in the background. Like
/// `MessageNotifications`, it uses neither providers nor the session.
abstract final class CallNotifications {
  static const Duration ringTime = Duration(seconds: 45);
  static const String answerAction = 'answer';
  static const String declineAction = 'decline';
  static const int _id = 2;

  /// Android repeats the sound until the notification goes away.
  static const int _insistent = 4;

  static final _vibration = Int64List.fromList([0, 900, 900]);
  static final _channel = AndroidNotificationChannel(
    'calls',
    'Calls',
    description: 'Incoming calls',
    importance: Importance.max,
    sound: const RawResourceAndroidNotificationSound('ringtone'),
    // Follows the ringtone volume, not that of notifications.
    audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
    vibrationPattern: _vibration,
  );

  static final _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> createChannel() async => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(_channel);

  static CallTap? readTap(NotificationResponse? response) {
    final call = CallPush.fromPayload(response?.payload);
    return call == null
        ? null
        : (callId: call.callId, isAnswer: response!.actionId == answerAction);
  }

  /// Starts ringing, or stops when the call is over.
  static Future<void> show(CallPush call) async {
    final left = ringTime - DateTime.now().difference(call.sentAt);
    if (call.isOver || left <= Duration.zero) return clear(call.callId);
    await _plugin.show(
      id: _id,
      title: call.caller,
      body: call.isVideo ? 'Incoming video call' : 'Incoming audio call',
      payload: call.payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: _channel.importance,
          sound: _channel.sound,
          audioAttributesUsage: _channel.audioAttributesUsage,
          vibrationPattern: _vibration,
          additionalFlags: Int32List.fromList([_insistent]),
          priority: Priority.max,
          category: AndroidNotificationCategory.call,
          visibility: NotificationVisibility.public,
          color: AppColors.primary,
          tag: call.callId,
          ongoing: true,
          autoCancel: false,
          // The clock of this phone may be wrong.
          timeoutAfter: left > ringTime
              ? ringTime.inMilliseconds
              : left.inMilliseconds,
          // Opens the app on a locked phone. Otherwise a banner stays on top.
          fullScreenIntent: true,
          actions: const [
            AndroidNotificationAction(
              declineAction,
              'Decline',
              titleColor: AppColors.error,
            ),
            AndroidNotificationAction(
              answerAction,
              'Answer',
              titleColor: AppColors.success,
              semanticAction: SemanticAction.call,
              showsUserInterface: true,
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> clear(String callId) =>
      _plugin.cancel(id: _id, tag: callId);
}
