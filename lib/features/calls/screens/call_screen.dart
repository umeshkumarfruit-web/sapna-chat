import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../providers/app_providers.dart';
import '../widgets/audio_call_view.dart';
import '../widgets/incoming_call_view.dart';
import '../widgets/video_call_view.dart';

/// Chooses the incoming, audio or video design. No call is ever placed.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({
    required this.userId,
    required this.type,
    required this.isIncoming,
    super.key,
  });

  final String userId;
  final CallType type;
  final bool isIncoming;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  late bool _ringing = widget.isIncoming;

  void _end() => context.canPop() ? context.pop() : context.go(AppRoutes.calls);

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider);
    final user = users[widget.userId];
    if (user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This person is not in the preview.')),
      );
    }
    final status = widget.isIncoming
        ? 'Answered in preview, no audio'
        : 'Calling preview, nobody is being rung';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF1B1310),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _ringing
              ? IncomingCallView(
                  key: const ValueKey('incoming'),
                  user: user,
                  type: widget.type,
                  onDecline: _end,
                  onAccept: () => setState(() => _ringing = false),
                )
              : widget.type == CallType.video
              ? VideoCallView(
                  key: const ValueKey('video'),
                  user: user,
                  me: ref.watch(currentUserProvider),
                  status: status,
                  onEnd: _end,
                )
              : AudioCallView(
                  key: const ValueKey('audio'),
                  user: user,
                  status: status,
                  onEnd: _end,
                ),
        ),
      ),
    );
  }
}
