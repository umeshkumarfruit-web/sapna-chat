import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/call_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/call_repository.dart';
import 'call_controller.dart';

final callsProvider = AsyncNotifierProvider<CallsController, List<CallModel>>(
  CallsController.new,
  retry: (_, _) => null,
);

/// Earlier calls, newest first. Loads older ones page by page.
class CallsController extends AsyncNotifier<List<CallModel>> {
  Timer? _timer;
  bool _isLoadingMore = false;
  bool _hasMore = false;

  @override
  Future<List<CallModel>> build() async {
    if (ref.watch(userIdProvider) == null) return const [];
    final events = ref.watch(callEventsProvider).listen((_) {
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 400), _refresh);
    });
    ref.onDispose(() {
      _timer?.cancel();
      unawaited(events.cancel());
    });
    final calls = await ref.watch(callRepositoryProvider).fetchAll();
    _hasMore = calls.length == CallRepository.pageSize;
    return calls;
  }

  /// Reloads quietly. If that fails, the list that is already there stays.
  Future<void> _refresh() async {
    try {
      final fresh = await ref.read(callRepositoryProvider).fetchAll();
      if (!ref.mounted) return;
      final ids = {for (final call in fresh) call.id};
      final isFull = fresh.length == CallRepository.pageSize;
      state = AsyncData([
        ...fresh,
        if (isFull)
          for (final call in state.value ?? const <CallModel>[])
            if (!ids.contains(call.id) &&
                !call.startedAt.isAfter(fresh.last.startedAt))
              call,
      ]);
      if (!isFull) _hasMore = false;
    } on AppException catch (error) {
      debugPrint('Calls not reloaded: ${error.type.name}');
    }
  }

  Future<void> loadMore() async {
    final calls = state.value ?? const <CallModel>[];
    if (_isLoadingMore || !_hasMore || calls.isEmpty) return;
    _isLoadingMore = true;
    try {
      final older = await ref
          .read(callRepositoryProvider)
          .fetchAll(before: calls.last.startedAt);
      if (!ref.mounted) return;
      _hasMore = older.length == CallRepository.pageSize;
      state = AsyncData([...?state.value, ...older]);
    } on AppException catch (error) {
      debugPrint('Older calls not loaded: ${error.type.name}');
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<void> clear() async {
    await ref.read(callRepositoryProvider).clear();
    if (!ref.mounted) return;
    _hasMore = false;
    state = const AsyncData([]);
  }
}
