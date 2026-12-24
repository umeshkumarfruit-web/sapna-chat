/// App-wide constants. Keys and addresses live in `core/config`.
abstract final class AppConfig {
  /// `--dart-define=APP_BRAND=vibe` builds the same app under its second name.
  /// `android/app/build.gradle.kts` reads it too.
  static const String appName = String.fromEnvironment('APP_BRAND') == 'vibe'
      ? 'Vibe Chat'
      : 'Sapna Chat';
  static const String tagline = 'Where every hello feels close';
  static const String website =
      'https://umeshkumarfruit-web.github.io/sapna-chat/';
  static const String version = '5.4.1';
  static const String supportEmail = 'support@example.com';

  static const int otpLength = 6;

  /// Keep in step with the SMS settings in Supabase (AUTHENTICATION_SETUP.md).
  static const int otpResendSeconds = 60;
  static const Duration otpLifetime = Duration(minutes: 5);

  static const Duration lastSeenInterval = Duration(minutes: 5);

  /// How long search waits for the next key before it asks the server.
  static const Duration searchDelay = Duration(milliseconds: 350);
  static const int searchPageSize = 20;
}
