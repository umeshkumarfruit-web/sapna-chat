import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Everything that can go wrong, with the sentence a person sees.
import '../../config/app_config.dart';

enum AppErrorType {
  network('You seem to be offline. Check your connection and try again.'),
  unavailable(
    '${AppConfig.appName} cannot be reached right now. Try again shortly.',
  ),
  rateLimited('Too many attempts. Wait a minute, then try again.'),
  invalidPhone('That mobile number is not valid. Check it and try again.'),
  accountNotFound('No account uses this number yet. Create one first.'),
  smsFailed('The code could not be sent. Try again in a few minutes.'),
  signInFailed('Google sign-in could not be opened. Try again.'),
  signInDisabled('Signing in by phone is switched off right now.'),
  otpInvalid('That code is not right, or it has expired.'),
  otpExpired('That code has expired. Ask for a new one.'),
  accountBlocked('This account cannot sign in.'),
  sessionExpired('Your session ended. Log in again.'),
  unauthorized('You do not have permission to do that.'),
  usernameTaken('That username is taken. Try another one.'),
  usernameReserved('That username is reserved. Try another one.'),
  usernameInvalid('Use 3 to 30 letters, numbers or underscores.'),
  profileInvalid('Some details are not valid. Check them and try again.'),
  imageInvalid('Choose a JPG, PNG or WebP photo.'),
  imageTooLarge('That photo is over 5 MB. Choose a smaller one.'),
  uploadFailed('The file could not be uploaded. Try again.'),
  requestExists('You have already asked to delete this account.'),
  friendRequestPending('You have already sent this person a request.'),
  friendRequestReceived(
    'This person has already sent you a request. You can accept it.',
  ),
  friendRequestGone('This request is no longer open.'),
  friendRequestLimit('You sent many requests today. Try again tomorrow.'),
  alreadyFriends('You are already friends.'),
  userUnavailable('This person is not available.'),
  userBlocked('You blocked this person. Unblock them first.'),
  conversationUnavailable('This conversation is not available.'),
  messagingUnavailable('You can only write to friends.'),
  messageUnavailable('This message is no longer available.'),
  messageInvalid('This message cannot be sent. Shorten it and try again.'),
  messageLimit('You are sending very fast. Wait a moment.'),
  editExpired('Messages can be edited for 15 minutes.'),
  deleteExpired('Messages can be deleted for everyone for 24 hours.'),
  callingUnavailable('You can only call friends.'),
  callUnavailable('This call has already ended.'),
  alreadyCalling('You are already in a call.'),
  callFull('Up to four people can be in a call.'),
  personBusy('This person is in another call.'),
  callLimit('You made many calls. Wait a few minutes, then try again.'),
  microphoneUnavailable(
    'Allow ${AppConfig.appName} to use your microphone, then call again.',
  ),
  storyUnavailable('This story has ended.'),
  storyInvalid('This story cannot be shared. Shorten it and try again.'),
  storyLimit('You shared many stories today. Try again tomorrow.'),
  fileInvalid('This type of file cannot be sent.'),
  fileTooLarge('Files can be up to 25 MB. Choose a smaller one.'),
  database('Your changes could not be saved. Try again.'),
  unknown('Something went wrong. Try again.');

  const AppErrorType(this.message);
  final String message;
}

/// The only exception type that repositories throw. It never carries server
/// text, so nothing internal can reach the screen.
@immutable
class AppException implements Exception {
  const AppException(this.type);

  /// Translates any library or network error.
  factory AppException.from(Object error) {
    final type = switch (error) {
      AppException(:final type) => type,
      TimeoutException() || http.ClientException() => AppErrorType.network,
      AuthException() => _auth(error),
      PostgrestException() => _database(error),
      StorageException() => _storage(error),
      _ when error.toString().contains('SocketException') =>
        AppErrorType.network,
      _ => AppErrorType.unknown,
    };
    if (kDebugMode && type == AppErrorType.unknown) {
      debugPrint('Unmapped error: ${error.runtimeType}');
    }
    return AppException(type);
  }

  final AppErrorType type;

  String get message => type.message;

  /// Whether the same request may succeed when it is simply made again.
  bool get isTemporary =>
      type == AppErrorType.network || type == AppErrorType.unavailable;

  static AppErrorType _auth(AuthException error) {
    if (error is AuthRetryableFetchException) {
      // No status code means that no answer arrived at all.
      return error.statusCode == null || error.statusCode == '0'
          ? AppErrorType.network
          : AppErrorType.unavailable;
    }
    if (error is AuthSessionMissingException) {
      return AppErrorType.sessionExpired;
    }
    final byCode = switch (error.code) {
      'otp_expired' || 'invalid_credentials' => AppErrorType.otpInvalid,
      'otp_disabled' => AppErrorType.accountNotFound,
      'over_sms_send_rate_limit' ||
      'over_request_rate_limit' => AppErrorType.rateLimited,
      'sms_send_failed' ||
      'hook_timeout' ||
      'hook_timeout_after_retry' ||
      'hook_payload_invalid_content_type' => AppErrorType.smsFailed,
      'phone_provider_disabled' ||
      'signup_disabled' => AppErrorType.signInDisabled,
      'user_banned' => AppErrorType.accountBlocked,
      'validation_failed' => AppErrorType.invalidPhone,
      'session_expired' ||
      'session_not_found' ||
      'refresh_token_not_found' ||
      'refresh_token_already_used' ||
      'bad_jwt' => AppErrorType.sessionExpired,
      _ => null,
    };
    if (byCode != null) return byCode;
    return switch (int.tryParse(error.statusCode ?? '')) {
      429 => AppErrorType.rateLimited,
      401 => AppErrorType.sessionExpired,
      403 => AppErrorType.unauthorized,
      final int code when code >= 500 => AppErrorType.unavailable,
      _ => AppErrorType.unknown,
    };
  }

  static AppErrorType _database(PostgrestException error) {
    // Codes raised by our own functions travel in the message.
    final raised = switch (error.message) {
      'username_taken' => AppErrorType.usernameTaken,
      'username_reserved' => AppErrorType.usernameReserved,
      'username_invalid' || 'username_required' => AppErrorType.usernameInvalid,
      'display_name_invalid' ||
      'profile_incomplete' => AppErrorType.profileInvalid,
      'request_pending' => AppErrorType.friendRequestPending,
      'request_received' => AppErrorType.friendRequestReceived,
      'request_unavailable' => AppErrorType.friendRequestGone,
      'request_limit' => AppErrorType.friendRequestLimit,
      'already_friends' => AppErrorType.alreadyFriends,
      'user_unavailable' => AppErrorType.userUnavailable,
      'user_blocked' => AppErrorType.userBlocked,
      'conversation_unavailable' => AppErrorType.conversationUnavailable,
      'messaging_unavailable' => AppErrorType.messagingUnavailable,
      'message_unavailable' => AppErrorType.messageUnavailable,
      'message_invalid' => AppErrorType.messageInvalid,
      'message_limit' => AppErrorType.messageLimit,
      'edit_expired' => AppErrorType.editExpired,
      'delete_expired' => AppErrorType.deleteExpired,
      'calling_unavailable' => AppErrorType.callingUnavailable,
      'call_unavailable' => AppErrorType.callUnavailable,
      'already_calling' => AppErrorType.alreadyCalling,
      'call_full' => AppErrorType.callFull,
      'person_busy' => AppErrorType.personBusy,
      'call_limit' => AppErrorType.callLimit,
      'story_unavailable' => AppErrorType.storyUnavailable,
      'story_invalid' => AppErrorType.storyInvalid,
      'story_limit' => AppErrorType.storyLimit,
      'media_invalid' => AppErrorType.fileInvalid,
      'profile_missing' || 'not_authenticated' => AppErrorType.sessionExpired,
      _ => null,
    };
    if (raised != null) return raised;
    return switch (error.code) {
      '23505' => AppErrorType.requestExists,
      '23514' || '22001' || '23502' => AppErrorType.profileInvalid,
      '42501' => AppErrorType.unauthorized,
      'PGRST301' ||
      'PGRST302' ||
      'PGRST303' ||
      '401' => AppErrorType.sessionExpired,
      'PGRST000' ||
      'PGRST001' ||
      'PGRST002' ||
      'PGRST003' ||
      '502' ||
      '503' ||
      '504' => AppErrorType.unavailable,
      _ => AppErrorType.database,
    };
  }

  static AppErrorType _storage(StorageException error) =>
      switch (error.statusCode) {
        '413' => AppErrorType.imageTooLarge,
        '415' => AppErrorType.imageInvalid,
        '401' => AppErrorType.sessionExpired,
        '403' => AppErrorType.unauthorized,
        _ => AppErrorType.uploadFailed,
      };

  @override
  bool operator ==(Object other) => other is AppException && other.type == type;

  @override
  int get hashCode => type.hashCode;

  @override
  String toString() => 'AppException(${type.name})';
}

/// Runs a backend call with a time limit and translates whatever it throws.
Future<T> guardRequest<T>(
  Future<T> Function() request, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  try {
    return await request().timeout(timeout);
  } on Object catch (error) {
    throw AppException.from(error);
  }
}
