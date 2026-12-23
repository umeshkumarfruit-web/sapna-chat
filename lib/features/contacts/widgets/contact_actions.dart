import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../chats/controllers/chats_controller.dart';
import '../controllers/contacts_controller.dart';

/// Opens the chat with [userId], or explains why there is none yet.
void openChat(BuildContext context, WidgetRef ref, String userId) {
  if (ref.read(chatProvider(userId)) == null) {
    AppFeedback.comingLater(context, 'Starting a new chat');
  } else {
    context.go(AppRoutes.chat(userId));
  }
}

/// The buttons that fit a contact's current status.
class ContactActions extends ConsumerWidget {
  const ContactActions({required this.contact, super.key});

  final ContactModel contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.read(contactsProvider.notifier);
    final id = contact.user.id;
    final compact = FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: context.text.labelMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
    return switch (contact.status) {
      ContactStatus.friend => IconButton(
        tooltip: 'Message ${contact.user.firstName}',
        color: context.palette.accentText,
        icon: const Icon(Icons.chat_bubble_outline_rounded),
        onPressed: () => openChat(context, ref, id),
      ),
      ContactStatus.none => FilledButton.icon(
        style: compact,
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
        label: const Text('Add friend'),
        onPressed: () {
          contacts.sendRequest(id);
          AppFeedback.show(
            context,
            'Preview only. ${contact.user.firstName} was not contacted.',
          );
        },
      ),
      ContactStatus.requestSent => OutlinedButton(
        style: compact.copyWith(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStatePropertyAll(context.palette.textPrimary),
        ),
        onPressed: () => contacts.cancelRequest(id),
        child: const Text('Cancel request'),
      ),
      ContactStatus.requestReceived => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          IconButton.outlined(
            tooltip: 'Reject ${contact.user.firstName}',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () => contacts.reject(id),
          ),
          FilledButton(
            style: compact,
            onPressed: () => contacts.accept(id),
            child: const Text('Accept'),
          ),
        ],
      ),
    };
  }
}
