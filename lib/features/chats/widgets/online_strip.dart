import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../../models/user_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../contacts/controllers/contacts_controller.dart';

/// Friends who are online, led by my own avatar.
class OnlineStrip extends ConsumerWidget {
  const OnlineStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final online = [
      for (final contact
          in ref.watch(contactsProvider).value ?? const <ContactModel>[])
        if (contact.status == ContactStatus.friend && contact.user.isOnline)
          contact.user,
    ];
    return SizedBox(
      height: 76 + MediaQuery.textScalerOf(context).scale(20),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
        children: [
          _Person(
            user: me,
            label: 'You',
            onTap: () => context.push(AppRoutes.profile),
          ),
          for (final user in online)
            _Person(
              user: user,
              label: user.firstName,
              onTap: () => context.go(AppRoutes.chat(user.id)),
            ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.user, required this.label, required this.onTap});

  final UserModel user;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 72,
      child: Column(
        spacing: 6,
        children: [
          AppAvatar.user(user, size: 54),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelSmall?.copyWith(
              color: context.palette.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );
}
