enum AppEnvironment { development, production }

/// Values passed at build time, never read from a bundled file:
///
/// `flutter run --dart-define-from-file=.env.development`
abstract final class EnvironmentConfig {
  static const String _environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Needs a paid SMS provider in Supabase, so it is off unless asked for.
  static const bool phoneLogin = bool.fromEnvironment('PHONE_LOGIN');

  static AppEnvironment get environment => _environment == 'production'
      ? AppEnvironment.production
      : AppEnvironment.development;
}
