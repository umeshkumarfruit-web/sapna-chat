import '../../models/call_model.dart';

/// Every location in the app. Build paths here, never by hand in a widget.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String phone = '/phone';
  static const String otp = '/otp';
  static const String profileSetup = '/setup/profile';
  static const String usernameSetup = '/setup/username';

  static const String chats = '/chats';
  static const String updates = '/updates';
  static const String calls = '/calls';
  static const String contacts = '/contacts';
  static const String archived = '/archived';

  static const String storyCreate = '/story/new';
  static const String storyText = '/story/new/text';
  static const String storyPhoto = '/story/new/photo';

  static const String profile = '/profile';
  static const String profileEdit = '/profile/edit';

  static const String settings = '/settings';
  static const String settingsAccount = '/settings/account';
  static const String settingsPrivacy = '/settings/privacy';
  static const String settingsBlocked = '/settings/privacy/blocked';
  static const String settingsWallpaper = '/settings/wallpaper';
  static const String settingsHistory = '/settings/history';
  static const String settingsArchive = '/settings/archive';
  static const String settingsNotifications = '/settings/notifications';
  static const String settingsAppearance = '/settings/appearance';
  static const String settingsHelp = '/settings/help';
  static const String settingsAbout = '/settings/about';
  static const String settingsDelete = '/settings/delete-account';

  static String chat(String id) => '$chats/$id';
  static String user(String id) => '/user/$id';
  static String story(String userId) => '/stories/$userId';
  static String call(String userId, CallType type, {bool incoming = false}) =>
      '/call/$userId?type=${type.name}${incoming ? '&incoming=true' : ''}';
}
