import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../contacts/controllers/contacts_controller.dart';
import '../controllers/call_controller.dart';

/// Lets the person choose a friend, and rings them.
Future<void> addPeople(BuildContext context, WidgetRef ref) async {
  final user = await showModalBottomSheet<UserModel>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => const _AddPeopleSheet(),
  );
  if (user == null || !context.mounted) return;
  try {
    await ref.read(callProvider.notifier).invite(user);
  } on AppException catch (error) {
    if (context.mounted) AppFeedback.show(context, error.message);
  }
}

class _AddPeopleSheet extends ConsumerWidget {
  const _AddPeopleSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(callProvider);
    final inCall = {
      call?.peer.id,
      for (final person in call?.people ?? const <CallPerson>[]) person.user.id,
    };
    final friends = [
      for (final contact in ref.watch(friendsProvider))
        if (!inCall.contains(contact.user.id)) contact.user,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Add to call', style: context.text.titleLarge),
            ),
            Expanded(
              child: friends.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'All your friends are in this call already.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final user in friends)
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 24,
                            ),
                            leading: AppAvatar.user(user, size: 42),
                            title: Text(user.name),
                            trailing: const Icon(Icons.add_call),
                            onTap: () => Navigator.pop(context, user),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
