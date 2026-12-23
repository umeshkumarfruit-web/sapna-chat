import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import 'contact_actions.dart';
import 'live_presence.dart';

/// Someone in a list: picture, name, username, one line of status, actions.
class UserCard extends StatelessWidget {
  const UserCard({required this.contact, super.key});

  final ContactModel contact;

  @override
  Widget build(BuildContext context) {
    final user = contact.user;
    final since = contact.since;
    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.user(user.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Row(
            spacing: 12,
            children: [
              ContactAvatar(contact: contact),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      '@${user.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall,
                    ),
                    if (contact.isPending)
                      Text(
                        since == null
                            ? 'Pending'
                            : 'Pending · ${DateLabels.ago(since)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(
                          color: context.palette.accentText,
                        ),
                      )
                    else
                      PresenceText(contact: contact),
                  ],
                ),
              ),
              ContactActions(contact: contact),
            ],
          ),
        ),
      ),
    );
  }
}
