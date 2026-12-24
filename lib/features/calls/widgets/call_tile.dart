import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import 'start_call.dart';

class CallTile extends ConsumerWidget {
  const CallTile({required this.call, super.key});

  final CallModel call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = call.peer;
    final others = call.othersCount;
    final name = [
      user.name.isEmpty ? 'Unavailable account' : user.name,
      if (others > 0) 'and $others more',
    ].join(' ');
    final missed = call.direction == CallDirection.missed;
    final isVideo = call.type == CallType.video;
    final (icon, label) = switch (call.direction) {
      CallDirection.incoming => (
        Icons.call_received_rounded,
        call.status == CallStatus.declined ? 'Declined' : 'Incoming',
      ),
      CallDirection.outgoing => (
        Icons.call_made_rounded,
        switch (call.status) {
          CallStatus.missed => 'No answer',
          CallStatus.declined => 'Declined',
          CallStatus.busy => 'Busy',
          _ => 'Outgoing',
        },
      ),
      CallDirection.missed => (Icons.call_missed_rounded, 'Missed'),
    };
    final details = [
      label,
      DateLabels.time(call.startedAt),
      if (call.status == CallStatus.ended) DateLabels.duration(call.duration),
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
      leading: AppAvatar.user(user, size: 50),
      title: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.titleMedium?.copyWith(
          color: missed ? context.colors.error : null,
        ),
      ),
      subtitle: Row(
        spacing: 5,
        children: [
          Icon(
            icon,
            size: 16,
            color: missed ? context.colors.error : context.palette.success,
          ),
          Flexible(
            child: Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      trailing: IconButton(
        tooltip: isVideo
            ? 'Video call ${user.firstName}'
            : 'Call ${user.firstName}',
        color: context.palette.accentText,
        icon: Icon(isVideo ? Icons.videocam_outlined : Icons.call_outlined),
        onPressed: call.canCall
            ? () => startCall(context, ref, user, call.type)
            : null,
      ),
      onTap: () => context.push(AppRoutes.user(user.id)),
    );
  }
}
