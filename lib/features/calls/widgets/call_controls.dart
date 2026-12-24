import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/call_controller.dart';
import '../services/call_peer.dart';
import 'call_button.dart';

/// The buttons below a running call.
List<Widget> callControls(WidgetRef ref, ActiveCall call) {
  final calls = ref.read(callProvider.notifier);
  final isRunning = call.phase != CallPhase.over;
  final size = call.isVideo ? 56.0 : 62.0;
  final mute = CallButton(
    icon: call.isMicOn ? Icons.mic_none_rounded : Icons.mic_off_rounded,
    label: call.isMicOn ? 'Mute' : 'Unmute',
    size: size,
    isActive: !call.isMicOn,
    onPressed: calls.toggleMicrophone,
  );
  final end = CallButton.end(onPressed: calls.hangUp);
  if (call.isVideo) {
    return [
      if (isRunning) ...[
        if (calls.hasCamera) ...[
          CallButton(
            icon: Icons.cameraswitch_outlined,
            label: 'Flip',
            size: size,
            isActive: !call.isFrontCamera,
            onPressed: calls.flipCamera,
          ),
          CallButton(
            icon: call.isCameraOn
                ? Icons.videocam_outlined
                : Icons.videocam_off_rounded,
            label: 'Camera',
            size: size,
            isActive: !call.isCameraOn,
            onPressed: calls.toggleCamera,
          ),
        ],
        mute,
      ],
      end,
    ];
  }
  return [
    if (isRunning) mute,
    end,
    if (isRunning && ref.watch(canSwitchSpeakerProvider))
      CallButton(
        icon: call.isSpeakerOn
            ? Icons.volume_up_rounded
            : call.hasHeadset
            ? Icons.headset_rounded
            : Icons.volume_down_rounded,
        label: call.hasHeadset && !call.isSpeakerOn ? 'Headset' : 'Speaker',
        isActive: call.isSpeakerOn,
        onPressed: calls.toggleSpeaker,
      ),
  ];
}
