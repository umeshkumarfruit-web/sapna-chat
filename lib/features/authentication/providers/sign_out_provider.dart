import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notifications/push_controller.dart';
import '../../presence/providers/presence_provider.dart';
import 'auth_provider.dart';

/// Logs out: first notifications, offline and last seen, while the session still allows it,
/// then the session itself. It stands apart because presence depends on auth.
final signOutProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await ref.read(pushProvider.notifier).leave();
    await ref.read(presenceProvider.notifier).leave();
    await ref.read(authProvider.notifier).signOut();
  },
);
