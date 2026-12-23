import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/contact_model.dart';
import '../../contacts/controllers/connection_list_controller.dart';
import '../data/blocked_user_repository.dart';

/// People the signed-in person blocked.
final blockedUsersProvider =
    AsyncNotifierProvider<BlockedUsersController, List<ContactModel>>(
      BlockedUsersController.new,
      retry: (_, _) => null,
    );

class BlockedUsersController extends ConnectionListController {
  @override
  Future<List<ContactModel>> load() =>
      ref.read(blockedUserRepositoryProvider).fetchAll();
}
