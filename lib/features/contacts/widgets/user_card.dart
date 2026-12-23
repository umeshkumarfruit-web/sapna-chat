import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import 'contact_actions.dart';

/// Profile preview card: photo, name, username, status and actions.
class UserCard extends StatelessWidget {
  const UserCard({required this.contact, super.key});

  final ContactModel contact;

  @override
  Widget build(BuildContext context) {
    final user = contact.user;
    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.user(user.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Row(
            spacing: 12,
            children: [
              AppAvatar.user(user),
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
                    Text(
                      user.isOnline ? 'Online' : 'Offline',
                      style: context.text.labelSmall?.copyWith(
                        color: user.isOnline
                            ? context.palette.accentText
                            : null,
                      ),
                    ),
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
