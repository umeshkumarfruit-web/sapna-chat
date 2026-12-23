import 'package:material_ui/material_ui.dart';

import '../../../models/user_model.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

class AudioCallView extends StatefulWidget {
  const AudioCallView({
    required this.user,
    required this.status,
    required this.onEnd,
    super.key,
  });

  final UserModel user;
  final String status;
  final VoidCallback onEnd;

  @override
  State<AudioCallView> createState() => _AudioCallViewState();
}

class _AudioCallViewState extends State<AudioCallView> {
  bool _muted = false;
  bool _speaker = false;

  @override
  Widget build(BuildContext context) => CallBackdrop(
    child: CallLayout(
      body: [
        PulsingAvatar(user: widget.user),
        CallTitle(name: widget.user.name, status: widget.status),
      ],
      controls: [
        CallButton(
          icon: _muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
          label: _muted ? 'Unmute' : 'Mute',
          isActive: _muted,
          onPressed: () => setState(() => _muted = !_muted),
        ),
        CallButton.end(onPressed: widget.onEnd),
        CallButton(
          icon: _speaker ? Icons.volume_up_rounded : Icons.volume_down_rounded,
          label: 'Speaker',
          isActive: _speaker,
          onPressed: () => setState(() => _speaker = !_speaker),
        ),
      ],
    ),
  );
}
