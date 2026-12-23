import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../chats/controllers/chats_controller.dart';
import '../controllers/contact_actions_controller.dart';

/// Opens the conversation with a friend, and makes it on first use.
Future<void> openChat(
  BuildContext context,
  WidgetRef ref,
  String userId,
) async {
  try {
    final chat = await ref.read(chatsProvider.notifier).open(userId);
    if (context.mounted) context.go(AppRoutes.chat(chat.id));
  } on AppException catch (error) {
    if (context.mounted) AppFeedback.show(context, error.message);
  }
}

/// Asks first when [action] is hard to undo, runs it, and says how it went.
Future<void> runContactAction(
  BuildContext context,
  WidgetRef ref,
  ContactAction action,
  ContactModel contact,
) async {
  final name = contact.user.firstName;
  // The row that was tapped may be gone when the answer arrives.
  final page = Navigator.of(context, rootNavigator: true).context;
  final actions = ref.read(contactActionsProvider.notifier);
  final question = switch (action) {
    ContactAction.remove => (
      title: 'Remove $name?',
      message:
          'You will no longer be friends. You can send a new request later.',
      action: 'Remove',
    ),
    ContactAction.block => (
      title: 'Block $name?',
      message:
          '$name cannot find you or send you requests. If you are friends, '
          'that ends too.',
      action: 'Block',
    ),
    _ => null,
  };
  if (question != null &&
      !await AppFeedback.confirm(
        context,
        title: question.title,
        message: question.message,
        action: question.action,
        destructive: true,
      )) {
    return;
  }

  String message;
  IconData? icon = Icons.check_circle_outline_rounded;
  try {
    if (!await actions.run(action, contact)) return;
    message = switch (action) {
      ContactAction.send => 'Friend request sent to $name.',
      ContactAction.accept => 'You and $name are now friends.',
      ContactAction.reject => 'Request rejected.',
      ContactAction.cancel => 'Request cancelled.',
      ContactAction.remove => '$name was removed from your contacts.',
      ContactAction.block => '$name is blocked.',
      ContactAction.unblock => '$name is unblocked.',
    };
  } on AppException catch (error) {
    message = error.message;
    icon = null;
  }
  if (page.mounted) AppFeedback.show(page, message, icon: icon);
}

/// The compact buttons beside a person in a list: only what fits the current
/// connection.
class ContactActions extends ConsumerWidget {
  const ContactActions({required this.contact, super.key});

  final ContactModel contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = contact.user.firstName;
    final isBusy = ref.watch(
      contactActionsProvider.select((ids) => ids.contains(contact.user.id)),
    );
    if (isBusy) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            semanticsLabel: 'Saving',
            color: context.colors.primary,
          ),
        ),
      );
    }
    void run(ContactAction action) =>
        runContactAction(context, ref, action, contact);
    final compact = FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: context.text.labelMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
    final quiet = compact.copyWith(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStatePropertyAll(context.palette.textPrimary),
    );
    return switch (contact.status) {
      ContactStatus.friend => PopupMenuButton<ContactAction>(
        tooltip: 'Options for $name',
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: run,
        itemBuilder: (context) => [
          PopupMenuItem(
            onTap: () => context.push(AppRoutes.user(contact.user.id)),
            child: const Text('View profile'),
          ),
          const PopupMenuItem(
            value: ContactAction.remove,
            child: Text('Remove friend'),
          ),
          PopupMenuItem(
            value: ContactAction.block,
            child: Text('Block', style: TextStyle(color: context.colors.error)),
          ),
        ],
      ),
      ContactStatus.none => IconButton.filled(
        tooltip: 'Add $name as a friend',
        style: IconButton.styleFrom(foregroundColor: Colors.white),
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
        onPressed: () => run(ContactAction.send),
      ),
      ContactStatus.requestSent => OutlinedButton(
        style: quiet,
        onPressed: () => run(ContactAction.cancel),
        child: const Text('Cancel'),
      ),
      ContactStatus.requestReceived => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          IconButton.outlined(
            tooltip: 'Reject $name',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () => run(ContactAction.reject),
          ),
          FilledButton(
            style: compact,
            onPressed: () => run(ContactAction.accept),
            child: const Text('Accept'),
          ),
        ],
      ),
      ContactStatus.blocked => OutlinedButton(
        style: quiet,
        onPressed: () => run(ContactAction.unblock),
        child: const Text('Unblock'),
      ),
    };
  }
}
