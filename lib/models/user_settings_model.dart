import 'package:flutter/foundation.dart';

/// Who can see a detail. Names match the values in the database.
enum Audience {
  everyone('Everyone'),
  contacts('My contacts'),
  nobody('Nobody');

  const Audience(this.label);
  final String label;

  static Audience parse(Object? value) =>
      values.asNameMap()[value] ?? Audience.nobody;
}

enum ThemeChoice {
  light,
  dark,
  system;

  static ThemeChoice parse(Object? value) =>
      values.asNameMap()[value] ?? ThemeChoice.light;
}

/// One row of `user_settings`.
@immutable
class UserSettingsModel {
  const UserSettingsModel({
    this.theme = ThemeChoice.light,
    this.notificationsEnabled = true,
    this.lastSeen = Audience.contacts,
    this.photo = Audience.everyone,
    this.readReceipts = true,
    this.phoneDiscoverable = false,
    this.keepArchived = true,
    this.notificationPreview = true,
  });

  factory UserSettingsModel.fromRow(Map<String, dynamic> row) =>
      UserSettingsModel(
        theme: ThemeChoice.parse(row['theme']),
        notificationsEnabled: row['notification_enabled'] == true,
        lastSeen: Audience.parse(row['last_seen_visibility']),
        photo: Audience.parse(row['profile_photo_visibility']),
        readReceipts: row['read_receipts_enabled'] == true,
        phoneDiscoverable: row['phone_discoverable'] == true,
        keepArchived: row['keep_archived'] == true,
        notificationPreview: row['notification_preview'] == true,
      );

  final ThemeChoice theme;
  final bool notificationsEnabled;
  final Audience lastSeen;
  final Audience photo;
  final bool readReceipts;

  /// Lets people who know the whole mobile number find this account.
  final bool phoneDiscoverable;

  /// Archived chats stay archived when a message arrives.
  final bool keepArchived;

  /// Notifications show the words of a message.
  final bool notificationPreview;

  Map<String, Object> toRow() => {
    'theme': theme.name,
    'notification_enabled': notificationsEnabled,
    'last_seen_visibility': lastSeen.name,
    'profile_photo_visibility': photo.name,
    'read_receipts_enabled': readReceipts,
    'phone_discoverable': phoneDiscoverable,
    'keep_archived': keepArchived,
    'notification_preview': notificationPreview,
  };

  UserSettingsModel copyWith({
    ThemeChoice? theme,
    bool? notificationsEnabled,
    Audience? lastSeen,
    Audience? photo,
    bool? readReceipts,
    bool? phoneDiscoverable,
    bool? keepArchived,
    bool? notificationPreview,
  }) => UserSettingsModel(
    theme: theme ?? this.theme,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    lastSeen: lastSeen ?? this.lastSeen,
    photo: photo ?? this.photo,
    readReceipts: readReceipts ?? this.readReceipts,
    phoneDiscoverable: phoneDiscoverable ?? this.phoneDiscoverable,
    keepArchived: keepArchived ?? this.keepArchived,
    notificationPreview: notificationPreview ?? this.notificationPreview,
  );
}
