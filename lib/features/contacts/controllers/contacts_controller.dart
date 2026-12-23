import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/contact_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../blocked_users/providers/blocked_users_provider.dart';
import '../data/contact_repository.dart';
import 'connection_list_controller.dart';

/// Friends and open requests of the signed-in person.
final contactsProvider =
    AsyncNotifierProvider<ContactsController, List<ContactModel>>(
      ContactsController.new,
      retry: (_, _) => null,
    );

class ContactsController extends ConnectionListController {
  @override
  Future<List<ContactModel>> load() =>
      ref.read(contactRepositoryProvider).fetchAll();
}

final friendsProvider = Provider<List<ContactModel>>(
  (ref) => [
    for (final c in ref.watch(contactsProvider).value ?? const <ContactModel>[])
      if (c.status == ContactStatus.friend) c,
  ],
);

/// Everyone with any connection, by user id. Null until it is known.
final connectionsByIdProvider = Provider<Map<String, ContactModel>?>((ref) {
  final contacts = ref.watch(contactsProvider).value;
  final blocked = ref.watch(blockedUsersProvider).value;
  if (contacts == null || blocked == null) return null;
  return {
    for (final c in contacts) c.user.id: c,
    for (final c in blocked) c.user.id: c,
  };
});

/// Someone's profile, asked again when our connection to them changes, because
/// that also changes what they let us see.
final userProfileProvider = FutureProvider.autoDispose
    .family<ContactModel?, String>((ref, userId) {
      if (ref.watch(userIdProvider) == null) return null;
      ref.watch(
        connectionsByIdProvider.select(
          (all) => all?[userId]?.status ?? ContactStatus.none,
        ),
      );
      return ref.watch(contactRepositoryProvider).fetchProfile(userId);
    }, retry: (_, _) => null);
