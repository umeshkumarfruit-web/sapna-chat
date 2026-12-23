import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/call_controller.dart';
import 'call_backdrop.dart';
import 'call_button.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

class IncomingCallView extends StatelessWidget {
  const IncomingCallView({
    required this.call,
    required this.onAccept,
    required this.onDecline,
    super.key,
  });

  final ActiveCall call;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) => CallBackdrop(
    child: CallLayout(
      body: [
        PulsingAvatar(user: call.peer),
        CallTitle(call: call),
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
          icon: call.isVideo ? Icons.videocam_rounded : Icons.call_rounded,
          label: 'Accept',
          size: 72,
          color: AppColors.success,
          onPressed: onAccept,
        ),
      ],
    ),
  );
}
