import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/calls/widgets/call_host.dart';
import 'features/contacts/controllers/contacts_controller.dart';
import 'features/notifications/push_controller.dart';
import 'features/presence/providers/presence_provider.dart';
import 'providers/app_providers.dart';

class SapnaChatApp extends ConsumerWidget {
  const SapnaChatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Presence runs for the whole session, not just on one screen.
    ref.listen(presenceProvider, (_, _) {});
    // So do contacts and blocks: requests must arrive whatever page is open.
    ref.listen(connectionsByIdProvider, (_, _) {});
    ref.listen(pushProvider, (_, _) {});
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      scrollBehavior: const _AppScrollBehavior(),
      builder: (_, child) => CallHost(child: child!),
    );
  }
}

/// Lets people drag horizontal lists with a mouse on desktop and web.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };
}
