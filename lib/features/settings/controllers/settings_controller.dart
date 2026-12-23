import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/chat_wallpaper.dart';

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
    this.keepArchived = true,
    this.blockedIds = const {'vikram'},
  });

  final ChatWallpaper wallpaper;
  final bool messageAlerts;
  final bool groupAlerts;
  final bool callAlerts;
  final bool vibrate;
  final AlertSound sound;
  final bool keepArchived;
  final Set<String> blockedIds;

  SettingsState copyWith({
    ChatWallpaper? wallpaper,
    bool? messageAlerts,
    bool? groupAlerts,
    bool? callAlerts,
    bool? vibrate,
    AlertSound? sound,
    bool? keepArchived,
    Set<String>? blockedIds,
  }) => SettingsState(
    wallpaper: wallpaper ?? this.wallpaper,
    messageAlerts: messageAlerts ?? this.messageAlerts,
    groupAlerts: groupAlerts ?? this.groupAlerts,
    callAlerts: callAlerts ?? this.callAlerts,
    vibrate: vibrate ?? this.vibrate,
    sound: sound ?? this.sound,
    keepArchived: keepArchived ?? this.keepArchived,
    blockedIds: blockedIds ?? this.blockedIds,
  );
}

final settingsProvider = NotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);

/// Preferences that stay on this device until a later phase needs them on the
/// account. See `user_settings_provider.dart` for the saved ones.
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
