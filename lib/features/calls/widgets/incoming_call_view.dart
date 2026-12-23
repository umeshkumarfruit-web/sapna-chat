import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/call_model.dart';
import '../../../models/user_model.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

class IncomingCallView extends StatelessWidget {
  const IncomingCallView({
    required this.user,
    required this.type,
    required this.onAccept,
    required this.onDecline,
    super.key,
  });

  final UserModel user;
  final CallType type;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final isVideo = type == CallType.video;
    return CallBackdrop(
      child: CallLayout(
        body: [
          PulsingAvatar(user: user),
          CallTitle(
            name: user.name,
            status: 'Incoming ${isVideo ? 'video' : 'audio'} call (preview)',
          ),
        ],
        controls: [
          CallButton(
            icon: Icons.call_end_rounded,
            label: 'Decline',
            size: 72,
            color: AppColors.error,
            onPressed: onDecline,
          ),
          CallButton(
            icon: isVideo ? Icons.videocam_rounded : Icons.call_rounded,
            label: 'Accept',
            size: 72,
            color: AppColors.success,
            onPressed: onAccept,
          ),
        ],
      ),
    );
  }
}
