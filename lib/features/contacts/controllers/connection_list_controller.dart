import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/contact_rows.dart';
import '../providers/connection_changes_provider.dart';

/// A list of people that Realtime keeps fresh: contacts, or blocked people.
abstract class ConnectionListController
    extends AsyncNotifier<List<ContactModel>> {
  /// One action often sends several signals. They lead to one reload.
  static const Duration _settle = Duration(milliseconds: 250);

  Timer? _timer;

  /// Answers to a question asked before the latest change are out of date.
  int _version = 0;

  Future<List<ContactModel>> load();

  @override
  Future<List<ContactModel>> build() async {
    final userId = ref.watch(userIdProvider);
    _version++;
    if (userId == null) return const [];
    ref
      ..listen(connectionChangesProvider, (_, next) {
        if (!next.hasValue) return;
        _timer?.cancel();
        _timer = Timer(_settle, refresh);
      })
      ..onDispose(() => _timer?.cancel());
    return load();
  }

  /// Reloads quietly. If that fails, the list that is already there stays.
  Future<void> refresh() async {
    final userId = ref.read(userIdProvider);
    if (userId == null) return;
    final version = ++_version;
    try {
      if (state.isLoading) {
        // The first load would otherwise finish later and win.
        try {
          await future;
        } on AppException {
          // It failed. This reload is the second chance.
        }
        if (!ref.mounted || version != _version) return;
      }
      final fresh = await load();
      if (ref.mounted &&
          version == _version &&
          ref.read(userIdProvider) == userId) {
        state = AsyncData(fresh);
      }
    } on AppException catch (error) {
      debugPrint('Connections not reloaded: ${error.type.name}');
    }
  }

  /// Shows a change that the server has just confirmed.
  void put(ContactModel contact) => _change(
    (list) => [
      for (final c in list)
        if (c.user.id != contact.user.id) c,
      contact,
    ]..sort(byName),
  );

  void remove(String userId) => _change(
    (list) => [
      for (final c in list)
        if (c.user.id != userId) c,
    ],
  );

  void _change(List<ContactModel> Function(List<ContactModel> list) change) {
    final list = state.value;
    if (list == null) return;
    _version++;
    state = AsyncData(change(list));
  }
}
