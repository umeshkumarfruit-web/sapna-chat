import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../controllers/call_controller.dart';
import '../services/call_platform.dart';
import 'call_status.dart';

/// Wraps the whole app: opens the call screen when a call begins, and shows a
/// bar that leads back to it while the person is elsewhere in the app.
class CallHost extends ConsumerStatefulWidget {
  const CallHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<CallHost> createState() => _CallHostState();
}

class _CallHostState extends ConsumerState<CallHost> {
  late final GoRouter _router = ref.read(routerProvider);
  bool _isOpen = false;

  /// The call has to wait until the start of the app is over.
  bool _isWaiting = false;

  /// Android needs a moment to bring the lock screen back. Until then, nobody
  /// may see the chats.
  bool _isCovered = false;
  bool _mayBeAboveLock = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_routeChanged);
    _lifecycle = AppLifecycleListener(
      onResume: () => setState(() => _isCovered = false),
    );
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_routeChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  bool get _isOnCallScreen {
    final matches = _router.routerDelegate.currentConfiguration;
    return matches.isNotEmpty && matches.last.matchedLocation == AppRoutes.call;
  }

  /// The router also reports while widgets are being built, so this waits.
  void _routeChanged() {
    if (_isOnCallScreen == _isOpen && !_isWaiting) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_isWaiting && !_isStarting) _openScreen();
      final wasOpen = _isOpen;
      setState(() => _isOpen = _isOnCallScreen);
      if (_isOpen) ref.read(openingCallProvider.notifier).stop();
      if (wasOpen && !_isOpen) unawaited(_leaveLock());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// A call may show above the lock screen. The rest of the app may not.
  Future<void> _leaveLock() async {
    if (!_mayBeAboveLock) return;
    _mayBeAboveLock = false;
    setState(() => _isCovered = true);
    final isLocked = await ref.read(hideBehindLockProvider)();
    // On a locked phone the cover stays until the person unlocks it.
    if (mounted && !isLocked) setState(() => _isCovered = false);
  }

  /// Whatever is opened before the first real page would be replaced by it.
  bool get _isStarting {
    final matches = _router.routerDelegate.currentConfiguration;
    return matches.isEmpty || matches.uri.path == AppRoutes.splash;
  }

  void _openScreen() {
    _isWaiting = _isStarting && ref.read(callProvider) != null;
    if (_isWaiting || ref.read(callProvider) == null) return;
    if (_isOnCallScreen) {
      ref.read(openingCallProvider.notifier).stop();
    } else {
      unawaited(_router.push(AppRoutes.call));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(openingCallProvider, (_, isOpening) {
      if (isOpening) {
        _mayBeAboveLock = true;
        _openScreen();
      } else if (!_isOnCallScreen) {
        unawaited(_leaveLock());
      }
    });
    ref.listen(callProvider, (before, now) {
      if (now == null) ref.read(openingCallProvider.notifier).stop();
      if (now != null && now.id != before?.id) {
        FocusManager.instance.primaryFocus?.unfocus();
        _openScreen();
      }
    });
    final call = ref.watch(callProvider);
    final isOpening = ref.watch(openingCallProvider);
    final showBar = call != null && !_isOpen && !isOpening;
    final app = Column(
      children: [
        if (showBar) _ReturnBar(call: call, onTap: _openScreen),
        Expanded(
          key: const ValueKey('app'),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: showBar,
            child: widget.child,
          ),
        ),
      ],
    );
    return Stack(
      fit: StackFit.expand,
      children: [app, if (isOpening || _isCovered) const _OpeningCall()],
    );
  }
}

class _OpeningCall extends StatelessWidget {
  const _OpeningCall();

  @override
  Widget build(BuildContext context) => const Material(
    color: Color(0xFF1B1310),
    child: Center(child: CircularProgressIndicator(color: Colors.white)),
  );
}

class _ReturnBar extends StatelessWidget {
  const _ReturnBar({required this.call, required this.onTap});

  final ActiveCall call;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = context.text.labelLarge?.copyWith(color: Colors.white);
    return Material(
      color: AppColors.primaryText,
      child: InkWell(
        onTap: onTap,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              spacing: 10,
              children: [
                const Icon(Icons.call_rounded, color: Colors.white, size: 20),
                // Once it is over, only the reason matters.
                if (call.phase == CallPhase.over)
                  Expanded(
                    child: CallStatusText(call: call, style: style),
                  )
                else ...[
                  Expanded(
                    child: Text(
                      'Return to call with ${call.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  CallStatusText(call: call, style: style),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
