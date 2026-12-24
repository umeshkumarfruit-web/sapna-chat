import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/call_controller.dart';
import 'call_backdrop.dart';
import 'call_controls.dart';
import 'call_layout.dart';
import 'call_title.dart';
import 'pulsing_avatar.dart';

class AudioCallView extends ConsumerWidget {
  const AudioCallView({required this.call, super.key});

  final ActiveCall call;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CallBackdrop(
    child: CallLayout(
      body: [
        PulsingAvatar(user: call.peer),
        CallTitle(call: call),
      ],
      controls: callControls(ref, call),
    ),
  );
}
