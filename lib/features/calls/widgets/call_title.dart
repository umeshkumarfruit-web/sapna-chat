import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../controllers/call_controller.dart';
import 'call_status.dart';

class CallTitle extends StatelessWidget {
  const CallTitle({required this.call, super.key});

  final ActiveCall call;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyLarge?.copyWith(color: Colors.white);
    final isMuted = call.phase == CallPhase.connected && !call.isPeerMicOn;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        spacing: 6,
        children: [
          Text(
            call.name,
            textAlign: TextAlign.center,
            style: context.text.displaySmall?.copyWith(color: Colors.white),
          ),
          Semantics(
            liveRegion: call.phase != CallPhase.connected,
            child: CallStatusText(call: call, style: style),
          ),
          if (isMuted) Text('Microphone off', style: style),
        ],
      ),
    );
  }
}
