import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/user_presence_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/presence_repository.dart';

/// This device's connection. Online while signed in, in the foreground and
/// actually connected.
final presenceProvider = NotifierProvider<PresenceController, ConnectionStatus>(
  PresenceController.new,
);

class PresenceController extends Notifier<ConnectionStatus> {
  StreamSubscription<ConnectionStatus>? _connection;
  Timer? _keepAlive;

  PresenceRepository get _presence => ref.read(presenceRepositoryProvider);

  @override
  ConnectionStatus build() {
    final userId = ref.watch(userIdProvider);
    if (userId == null) return ConnectionStatus.offline;
    final lifecycle = AppLifecycleListener(
      onShow: () => _start(userId),
      onHide: () => unawaited(leave()),
    );
    ref.onDispose(() {
      lifecycle.dispose();
      unawaited(_stop());
    });
    // After build, because the stream answers at once.
    Future.microtask(() {
      if (ref.mounted) _start(userId);
    });
    return ConnectionStatus.connecting;
  }

  void _start(String userId) {
    if (_connection != null) return;
    _connection = _presence.announce(userId).listen((status) {
      final wasOnline = state == ConnectionStatus.online;
      state = status;
      if (status == ConnectionStatus.online && !wasOnline) _touch(online: true);
    });
    // One small write every few minutes keeps last seen useful after a crash.
    _keepAlive = Timer.periodic(AppConfig.lastSeenInterval, (_) {
      if (state == ConnectionStatus.online) _touch(online: true);
    });
  }

  Future<void> _stop() async {
    _keepAlive?.cancel();
    _keepAlive = null;
    final connection = _connection;
    _connection = null;
    await connection?.cancel();
  }

  Future<void> _touch({required bool online}) async {
    try {
      await _presence.touch(online: online);
    } on AppException catch (error) {
      // Last seen is a courtesy. It must never interrupt anyone.
      debugPrint('Last seen not saved: ${error.type.name}');
    }
  }

  /// Goes offline on purpose: the app was hidden, or someone is signing out.
  Future<void> leave() async {
    if (_connection == null) return;
    // Shown at once. Closing the channel can take a moment.
    state = ConnectionStatus.offline;
    await _stop();
    await _touch(online: false);
  }
}

/// Whether someone is online. Every widget that asks about the same person
/// shares one channel, and it closes with the last of them. Ask only about
/// people whose `canSeePresence` is true: the server refuses the rest.
final userOnlineProvider = StreamProvider.autoDispose.family<bool, String>((
  ref,
  userId,
) async* {
  yield false;
  // Rows that only fly past while scrolling never open a channel.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (!ref.mounted) return;
  yield* ref.read(presenceRepositoryProvider).watch(userId);
});

/// When someone was last here, or null when that is hidden or unknown.
final lastSeenProvider = FutureProvider.autoDispose.family<DateTime?, String>((
  ref,
  userId,
) async {
  // Asked again when they leave.
  if (ref.watch(userOnlineProvider(userId)).value ?? false) return null;
  try {
    final times = await ref.read(presenceRepositoryProvider).lastSeen([userId]);
    return times[userId];
  } on AppException {
    return null;
  }
});
