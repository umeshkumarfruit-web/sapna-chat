import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/call_model.dart';
import '../../../providers/app_providers.dart';

final callsProvider = AsyncNotifierProvider<CallsController, List<CallModel>>(
  CallsController.new,
);

class CallsController extends AsyncNotifier<List<CallModel>> {
  @override
  Future<List<CallModel>> build() =>
      ref.watch(callRepositoryProvider).fetchCalls();

  void clear() => state = const AsyncData([]);
}
