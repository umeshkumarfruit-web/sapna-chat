/// App-wide configuration.
///
/// Phase 2 will add the Supabase URL and anon key here, read with
/// `String.fromEnvironment` so that no secret is ever committed.
abstract final class AppConfig {
  static const String appName = 'Sapna Chat';
  static const String tagline = 'Where every hello feels close';
  static const String version = '1.0.0';
  static const String supportEmail = 'support@example.com';

  /// True while the app runs on sample data and has no backend. The UI uses it
  /// to tell people honestly which actions are previews.
  static const bool isPreview = true;

  static const int otpLength = 6;
  static const int otpResendSeconds = 30;

  /// How long mock repositories take to answer, so loading states are visible.
  static const Duration mockLatency = Duration(milliseconds: 700);
}
