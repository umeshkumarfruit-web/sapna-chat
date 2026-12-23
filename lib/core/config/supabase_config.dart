import 'dart:convert';

import 'environment_config.dart';

/// Why the app cannot connect, in words a developer can act on.
enum ConfigurationProblem {
  missing('Add SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY to your env file.'),
  invalidUrl('SUPABASE_URL must look like https://your-project.supabase.co.'),
  insecureUrl('SUPABASE_URL must use https outside local development.'),
  secretKey(
    'That is a secret key. Use the publishable key, and replace the secret '
    'key in Supabase, because it may be inside this build.',
  ),
  startFailed('Supabase could not start with these values.');

  const ConfigurationProblem(this.message);
  final String message;
}

abstract final class SupabaseConfig {
  static const String avatarsBucket = 'avatars';

  /// Where Google sign-in returns to in the Android and iOS apps. Must match
  /// AndroidManifest.xml, Info.plist and the redirect URLs in Supabase.
  static const String appCallback = 'com.sapnachat.app://login-callback';

  /// Accepts only one-time codes, which work solely on the device that asked
  /// for them. A link can therefore never sign someone in to another account.
  static bool isSignInReturn(Uri uri) =>
      uri.queryParameters.containsKey('code') &&
      (uri.scheme == 'https' ||
          uri.scheme == 'http' ||
          uri.toString().startsWith('$appCallback?'));

  static const int maxAvatarBytes = 5 * 1024 * 1024;

  /// Returns null when [url] and [key] are safe to use.
  static ConfigurationProblem? check(
    String url,
    String key, {
    required AppEnvironment environment,
  }) {
    if (url.isEmpty || key.isEmpty || url.contains('your-project')) {
      return ConfigurationProblem.missing;
    }
    if (isSecretKey(key)) return ConfigurationProblem.secretKey;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      return ConfigurationProblem.invalidUrl;
    }
    if (uri.scheme == 'https') return null;
    // Plain http is only for `supabase start` on this machine or network.
    return uri.scheme == 'http' && environment == AppEnvironment.development
        ? null
        : ConfigurationProblem.insecureUrl;
  }

  /// True for `sb_secret_...` keys and legacy service_role tokens.
  static bool isSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;
    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'service_role';
    } on FormatException {
      return false;
    }
  }
}
