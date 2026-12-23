import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../controllers/call_controller.dart';
import '../widgets/audio_call_view.dart';
import '../widgets/incoming_call_view.dart';
import '../widgets/video_call_view.dart';

/// The running call. Leaving this screen does not end it: `CallHost` then shows
/// a bar that leads back.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key});

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  /// Kept so that the screen does not go blank while it closes.
  ActiveCall? _last;

  @override
  void initState() {
    super.initState();
    // A bookmark or a page refresh: there is no call to show.
    if (ref.read(callProvider) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
    }
  }

  void _leave() {
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go(AppRoutes.calls);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(callProvider, (_, now) {
      if (now == null) _leave();
    });
    final call = _last = ref.watch(callProvider) ?? _last;
    if (call == null) return const ColoredBox(color: Color(0xFF1B1310));
    final calls = ref.read(callProvider.notifier);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF1B1310),
        body: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: call.phase == CallPhase.incoming
                  ? IncomingCallView(
                      key: const ValueKey('incoming'),
                      call: call,
                      onDecline: calls.hangUp,
                      onAccept: calls.accept,
                    )
                  : call.isVideo
                  ? VideoCallView(key: const ValueKey('video'), call: call)
                  : AudioCallView(key: const ValueKey('audio'), call: call),
            ),
            if (call.phase != CallPhase.incoming)
              Positioned(
                top: 0,
                left: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: IconButton(
                      tooltip: 'Back to the app',
                      color: Colors.white,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      iconSize: 32,
                      onPressed: _leave,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
