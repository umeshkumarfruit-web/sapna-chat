/// App-wide constants. Keys and addresses live in `core/config`.
abstract final class AppConfig {
  static const String appName = 'Sapna Chat';
  static const String tagline = 'Where every hello feels close';
  static const String version = '2.0.0';
  static const String supportEmail = 'support@example.com';

  static const int otpLength = 6;

  /// Keep in step with the SMS settings in Supabase (AUTHENTICATION_SETUP.md).
  static const int otpResendSeconds = 60;
  static const Duration otpLifetime = Duration(minutes: 5);

  static const Duration lastSeenInterval = Duration(minutes: 5);

  /// How long mock repositories take to answer, so loading states are visible.
  static const Duration mockLatency = Duration(milliseconds: 700);
}
