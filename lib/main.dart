import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/theme/app_typography.dart';
import 'features/notifications/push_service.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTypography.load();
  final problem = await SupabaseService.initialize();
  final push = problem == null
      ? await FirebasePushService.start()
      : const NoPushService();
  runApp(
    ProviderScope(
      overrides: [
        configurationProblemProvider.overrideWithValue(problem),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const SapnaChatApp(),
    ),
  );
}
