import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/chat_wallpaper.dart';

enum Audience {
  everyone('Everyone'),
  contacts('My contacts'),
  nobody('Nobody');

  const Audience(this.label);
  final String label;
}

enum AlertSound {
  dream('Dream chime'),
  bubble('Bubble'),
  bell('Temple bell'),
  none('None');

  const AlertSound(this.label);
  final String label;
}

@immutable
class SettingsState {
  const SettingsState({
    this.wallpaper = ChatWallpaper.stars,
    this.messageAlerts = true,
    this.groupAlerts = true,
    this.callAlerts = true,
    this.vibrate = true,
    this.sound = AlertSound.dream,
    this.lastSeen = Audience.contacts,
    this.photo = Audience.everyone,
    this.readReceipts = true,
    this.keepArchived = true,
    this.blockedIds = const {'vikram'},
  });

  final ChatWallpaper wallpaper;
  final bool messageAlerts;
  final bool groupAlerts;
  final bool callAlerts;
  final bool vibrate;
  final AlertSound sound;
  final Audience lastSeen;
  final Audience photo;
  final bool readReceipts;
  final bool keepArchived;
  final Set<String> blockedIds;

  SettingsState copyWith({
    ChatWallpaper? wallpaper,
    bool? messageAlerts,
    bool? groupAlerts,
    bool? callAlerts,
    bool? vibrate,
    AlertSound? sound,
    Audience? lastSeen,
    Audience? photo,
    bool? readReceipts,
    bool? keepArchived,
    Set<String>? blockedIds,
  }) => SettingsState(
    wallpaper: wallpaper ?? this.wallpaper,
    messageAlerts: messageAlerts ?? this.messageAlerts,
    groupAlerts: groupAlerts ?? this.groupAlerts,
    callAlerts: callAlerts ?? this.callAlerts,
    vibrate: vibrate ?? this.vibrate,
    sound: sound ?? this.sound,
    lastSeen: lastSeen ?? this.lastSeen,
    photo: photo ?? this.photo,
    readReceipts: readReceipts ?? this.readReceipts,
    keepArchived: keepArchived ?? this.keepArchived,
    blockedIds: blockedIds ?? this.blockedIds,
  );
}

final settingsProvider = NotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);

/// Preferences in memory. A later phase saves them to the account.
class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() => const SettingsState();

  void update(SettingsState Function(SettingsState current) change) =>
      state = change(state);

  void toggleBlocked(String userId) => update((s) {
    final ids = {...s.blockedIds};
    if (!ids.remove(userId)) ids.add(userId);
    return s.copyWith(blockedIds: ids);
  });
}
