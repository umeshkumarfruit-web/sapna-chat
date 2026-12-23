import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/call_controller.dart';
import '../services/call_peer.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

class AudioCallView extends ConsumerWidget {
  const AudioCallView({required this.call, super.key});

  final ActiveCall call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.read(callProvider.notifier);
    return CallBackdrop(
      child: CallLayout(
        body: [
          PulsingAvatar(user: call.peer),
          CallTitle(call: call),
        ],
        controls: [
          if (call.phase != CallPhase.over) MuteButton(call: call),
          CallButton.end(onPressed: calls.hangUp),
          if (call.phase != CallPhase.over &&
              ref.watch(canSwitchSpeakerProvider))
            CallButton(
              icon: call.isSpeakerOn
                  ? Icons.volume_up_rounded
                  : Icons.volume_down_rounded,
              label: 'Speaker',
              isActive: call.isSpeakerOn,
              onPressed: calls.toggleSpeaker,
            ),
        ],
      ),
    );
  }
}

class MuteButton extends ConsumerWidget {
  const MuteButton({required this.call, this.size = 62, super.key});

  final ActiveCall call;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CallButton(
    icon: call.isMicOn ? Icons.mic_none_rounded : Icons.mic_off_rounded,
    label: call.isMicOn ? 'Mute' : 'Unmute',
    size: size,
    isActive: !call.isMicOn,
    onPressed: ref.read(callProvider.notifier).toggleMicrophone,
  );
}
