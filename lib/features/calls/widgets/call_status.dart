import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../controllers/call_controller.dart';

/// What the call is doing right now, or how long it has lasted.
class CallStatusText extends StatefulWidget {
  const CallStatusText({required this.call, this.style, super.key});

  final ActiveCall call;
  final TextStyle? style;

  static String clock(Duration time) {
    String two(int n) => n.toString().padLeft(2, '0');
    final minutes = two(time.inMinutes.remainder(60));
    final seconds = two(time.inSeconds.remainder(60));
    return time.inHours > 0
        ? '${time.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  State<CallStatusText> createState() => _CallStatusTextState();
}

class _CallStatusTextState extends State<CallStatusText> {
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final text = switch (call.phase) {
      CallPhase.incoming =>
        'Incoming ${call.isGroup ? 'group ' : ''}'
            '${call.isVideo ? 'video' : 'audio'} call',
      CallPhase.calling => 'Calling…',
      CallPhase.connecting => 'Connecting…',
      CallPhase.reconnecting => 'Reconnecting…',
      CallPhase.over => call.notice ?? 'Call ended',
      CallPhase.connected => [
        if (call.isSharing) 'Sharing screen',
        CallStatusText.clock(
          DateTime.now().difference(call.connectedAt ?? DateTime.now()),
        ),
      ].join(' · '),
    };
    return Text(text, textAlign: TextAlign.center, style: widget.style);
  }
}
