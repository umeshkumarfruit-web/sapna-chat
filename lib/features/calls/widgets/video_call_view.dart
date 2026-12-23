import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

/// Video call design. The camera stays off: both tiles show avatars.
class VideoCallView extends StatefulWidget {
  const VideoCallView({
    required this.user,
    required this.me,
    required this.status,
    required this.onEnd,
    super.key,
  });

  final UserModel user;
  final UserModel me;
  final String status;
  final VoidCallback onEnd;

  @override
  State<VideoCallView> createState() => _VideoCallViewState();
}

class _VideoCallViewState extends State<VideoCallView> {
  bool _muted = false;
  bool _cameraOff = false;
  bool _front = true;

  @override
  Widget build(BuildContext context) => CallBackdrop(
    child: Stack(
      children: [
        CallLayout(
          body: [
            const SizedBox(height: 120),
            PulsingAvatar(user: widget.user, size: 132),
            CallTitle(name: widget.user.name, status: widget.status),
          ],
          controls: [
            CallButton(
              icon: Icons.cameraswitch_outlined,
              label: 'Flip',
              size: 56,
              isActive: !_front,
              onPressed: () => setState(() => _front = !_front),
            ),
            CallButton(
              icon: _cameraOff
                  ? Icons.videocam_off_rounded
                  : Icons.videocam_outlined,
              label: 'Camera',
              size: 56,
              isActive: _cameraOff,
              onPressed: () => setState(() => _cameraOff = !_cameraOff),
            ),
            CallButton(
              icon: _muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
              label: _muted ? 'Unmute' : 'Mute',
              size: 56,
              isActive: _muted,
              onPressed: () => setState(() => _muted = !_muted),
            ),
            CallButton.end(onPressed: widget.onEnd),
          ],
        ),
        Positioned(
          top: 14,
          right: 16,
          child: _SelfPreview(
            me: widget.me,
            isOff: _cameraOff,
            isFront: _front,
          ),
        ),
      ],
    ),
  );
}

class _SelfPreview extends StatelessWidget {
  const _SelfPreview({
    required this.me,
    required this.isOff,
    required this.isFront,
  });

  final UserModel me;
  final bool isOff;
  final bool isFront;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.medium,
    width: 108,
    height: 152,
    decoration: BoxDecoration(
      color: isOff ? const Color(0xFF2A1F1A) : context.colors.secondary,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white54, width: 1.5),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        if (isOff)
          const Icon(Icons.videocam_off_rounded, color: Colors.white, size: 34)
        else
          AppAvatar.user(me, size: 60, showStatus: false),
        Text(
          isOff ? 'Camera off' : (isFront ? 'Front camera' : 'Back camera'),
          style: context.text.labelSmall?.copyWith(
            color: isOff ? Colors.white : const Color(0xFF292929),
          ),
        ),
      ],
    ),
  );
}
