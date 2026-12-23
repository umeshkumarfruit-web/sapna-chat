import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/environment_config.dart';
import '../core/config/supabase_config.dart';

abstract final class SupabaseService {
  /// Starts the client and restores a saved session. Returns a problem instead
  /// of throwing, so the app can explain it on screen.
  static Future<ConfigurationProblem?> initialize() async {
    final problem = SupabaseConfig.check(
      EnvironmentConfig.supabaseUrl,
      EnvironmentConfig.supabasePublishableKey,
      environment: EnvironmentConfig.environment,
    );
    if (problem != null) return problem;
    try {
      await Supabase.initialize(
        url: EnvironmentConfig.supabaseUrl,
        publishableKey: EnvironmentConfig.supabasePublishableKey,
        // Sign-in uses codes, so links must never start a session.
        authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
        debug: false,
      );
      return null;
    } on Object catch (error) {
      debugPrint('Supabase could not start: ${error.runtimeType}');
      return ConfigurationProblem.startFailed;
    }
  }
}

/// Null when the app is ready to use Supabase. Set once in `main`.
final configurationProblemProvider = Provider<ConfigurationProblem?>(
  (ref) => ConfigurationProblem.missing,
);

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);
