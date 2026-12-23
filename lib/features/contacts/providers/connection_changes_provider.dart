import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/providers/auth_provider.dart';
import '../data/contact_repository.dart';

/// Counts up whenever the signed-in person's connections may have changed.
/// The only subscription to that channel: every list listens to this.
final connectionChangesProvider = StreamProvider<int>((ref) {
  final userId = ref.watch(userIdProvider);
  if (userId == null) return const Stream.empty();
  var count = 0;
  return ref
      .watch(contactRepositoryProvider)
      .changes(userId)
      .map((_) => count++);
});
