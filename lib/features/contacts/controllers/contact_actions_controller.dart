import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../blocked_users/data/blocked_user_repository.dart';
import '../../blocked_users/providers/blocked_users_provider.dart';
import '../../friend_requests/data/friend_request_repository.dart';
import '../data/contact_repository.dart';
import 'contacts_controller.dart';

enum ContactAction { send, accept, reject, cancel, remove, block, unblock }

/// Changes connections. The state holds the ids of people whose change is on
/// its way, so that their buttons can wait.
final contactActionsProvider =
    NotifierProvider<ContactActionsController, Set<String>>(
      ContactActionsController.new,
    );

class ContactActionsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  /// Returns false when a change to this person is already on its way. Throws
  /// an [AppException] when the server refuses.
  Future<bool> run(ContactAction action, ContactModel contact) async {
    final id = contact.user.id;
    if (state.contains(id)) return false;
    state = {...state, id};
    // Kept from here, because an action may outlive its screen.
    final contacts = ref.read(contactsProvider.notifier);
    final blocked = ref.read(blockedUsersProvider.notifier);
    try {
      final requestId = await _send(action, contact);
      if (!ref.mounted) return true;
      switch (action) {
        case ContactAction.send:
          contacts.put(
            contact.withStatus(ContactStatus.requestSent, requestId: requestId),
          );
        case ContactAction.accept:
          contacts.put(contact.withStatus(ContactStatus.friend));
        case ContactAction.reject || ContactAction.cancel:
          contacts.remove(id);
        case ContactAction.remove:
          contacts.remove(id);
        case ContactAction.block:
          contacts.remove(id);
          blocked.put(
            contact.withStatus(ContactStatus.blocked, canSeePresence: false),
          );
        case ContactAction.unblock:
          blocked.remove(id);
      }
      return true;
    } finally {
      if (ref.mounted) {
        state = {...state}..remove(id);
        // After a refusal too: it usually means that this screen was behind.
        unawaited(contacts.refresh());
        if (action == ContactAction.block || action == ContactAction.unblock) {
          unawaited(blocked.refresh());
        }
      }
    }
  }

  Future<String?> _send(ContactAction action, ContactModel contact) async {
    final id = contact.user.id;
    final requests = ref.read(friendRequestRepositoryProvider);
    String requestId() =>
        contact.requestId ??
        (throw const AppException(AppErrorType.friendRequestGone));
    switch (action) {
      case ContactAction.send:
        return requests.send(id);
      case ContactAction.accept:
        await requests.accept(requestId());
      case ContactAction.reject:
        await requests.reject(requestId());
      case ContactAction.cancel:
        await requests.cancel(requestId());
      case ContactAction.remove:
        await ref.read(contactRepositoryProvider).removeFriend(id);
      case ContactAction.block:
        await ref.read(blockedUserRepositoryProvider).block(id);
      case ContactAction.unblock:
        await ref.read(blockedUserRepositoryProvider).unblock(id);
    }
    return null;
  }
}
