import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../controllers/call_controller.dart';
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

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  bool get _isOnCallScreen {
    final matches = _router.routerDelegate.currentConfiguration;
    return matches.isNotEmpty && matches.last.matchedLocation == AppRoutes.call;
  }

  /// The router also reports while widgets are being built, so this waits.
  void _routeChanged() {
    if (_isOnCallScreen == _isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _isOpen = _isOnCallScreen);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _openScreen() {
    if (!_isOnCallScreen) unawaited(_router.push(AppRoutes.call));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(callProvider, (before, now) {
      if (now != null && now.id != before?.id) {
        FocusManager.instance.primaryFocus?.unfocus();
        _openScreen();
      }
    });
    final call = ref.watch(callProvider);
    final showBar = call != null && !_isOpen;
    return Column(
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
  }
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
