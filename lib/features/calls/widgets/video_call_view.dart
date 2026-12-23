import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../controllers/call_controller.dart';
import 'audio_call_view.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

/// The other person fills the screen, the own picture sits in the corner.
class VideoCallView extends ConsumerWidget {
  const VideoCallView({required this.call, super.key});

  final ActiveCall call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.read(callProvider.notifier);
    final hasPicture = call.connectedAt != null && call.isPeerCameraOn;
    final hasCamera = calls.hasCamera;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasPicture) ...[
          const ColoredBox(color: Colors.black),
          calls.view(local: false),
          // Keeps names and buttons readable on a bright picture.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black54,
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black87,
                  ],
                  stops: [0, 0.28, 0.62, 1],
                ),
              ),
            ),
          ),
        ],
        _Shade(
          isClear: hasPicture,
          child: CallLayout(
            body: [
              if (!hasPicture) ...[
                const SizedBox(height: 120),
                PulsingAvatar(user: call.peer, size: 132),
                CallTitle(call: call),
              ],
            ],
            controls: [
              if (call.phase != CallPhase.over) ...[
                if (hasCamera) ...[
                  CallButton(
                    icon: Icons.cameraswitch_outlined,
                    label: 'Flip',
                    size: 56,
                    isActive: !call.isFrontCamera,
                    onPressed: calls.flipCamera,
                  ),
                  CallButton(
                    icon: call.isCameraOn
                        ? Icons.videocam_outlined
                        : Icons.videocam_off_rounded,
                    label: 'Camera',
                    size: 56,
                    isActive: !call.isCameraOn,
                    onPressed: calls.toggleCamera,
                  ),
                ],
                MuteButton(call: call, size: 56),
              ],
              CallButton.end(onPressed: calls.hangUp),
            ],
          ),
        ),
        if (hasPicture)
          Positioned(
            top: 0,
            left: 56,
            right: 132,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: CallTitle(call: call),
              ),
            ),
          ),
        if (call.phase != CallPhase.over)
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 16, 0),
                child: _SelfView(call: call, hasCamera: hasCamera),
              ),
            ),
          ),
      ],
    );
  }
}

/// The dusk gradient, or nothing while the other person's picture is there.
class _Shade extends StatelessWidget {
  const _Shade({required this.isClear, required this.child});

  final bool isClear;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      isClear ? SafeArea(child: child) : CallBackdrop(child: child);
}

class _SelfView extends ConsumerWidget {
  const _SelfView({required this.call, required this.hasCamera});

  final ActiveCall call;
  final bool hasCamera;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    width: 108,
    height: 152,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFF2A1F1A),
      borderRadius: BorderRadius.circular(20),
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white54, width: 1.5),
    ),
    child: call.isCameraOn
        ? Semantics(
            label: 'Your camera',
            child: ref
                .read(callProvider.notifier)
                .view(local: true, mirror: call.isFrontCamera),
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                color: Colors.white,
                size: 34,
              ),
              Text(
                call.phase == CallPhase.calling && !hasCamera
                    ? 'Camera'
                    : hasCamera
                    ? 'Camera off'
                    : 'No camera',
                style: context.text.labelSmall?.copyWith(color: Colors.white),
              ),
            ],
          ),
  );
}
