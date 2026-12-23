import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/phone_query.dart';
import '../data/user_search_repository.dart';

@immutable
class UserSearchState {
  const UserSearchState({
    this.query = '',
    this.people = const [],
    this.next,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  final String query;
  final List<ContactModel> people;
  final SearchCursor? next;

  /// The first page of [query] is on its way.
  final bool isLoading;
  final bool isLoadingMore;

  /// Why the last page did not arrive. Rows that did arrive stay.
  final AppErrorType? error;
}

final userSearchProvider =
    NotifierProvider.autoDispose<UserSearchController, UserSearchState>(
      UserSearchController.new,
    );

class UserSearchController extends Notifier<UserSearchState> {
  /// The server asks for this many too.
  static const int minLength = 2;

  Timer? _timer;

  /// Answers to an older question are dropped.
  int _version = 0;

  @override
  UserSearchState build() {
    ref
      ..watch(userIdProvider)
      ..onDispose(() => _timer?.cancel());
    return const UserSearchState();
  }

  void setQuery(String text) {
    final query = text.trim();
    if (query == state.query) return;
    _timer?.cancel();
    _version++;
    if (query.replaceFirst('@', '').length < minLength) {
      state = UserSearchState(query: query);
      return;
    }
    state = UserSearchState(query: query, isLoading: true);
    _timer = Timer(AppConfig.searchDelay, _load);
  }

  void retry() {
    if (state.people.isNotEmpty) {
      _more();
    } else if (!state.isLoading) {
      state = UserSearchState(query: state.query, isLoading: true);
      unawaited(_load());
    }
  }

  /// Safe to call often. After a failure, only [retry] asks again.
  void loadMore() {
    if (state.error == null) _more();
  }

  void _more() {
    final now = state;
    if (now.next == null || now.isLoading || now.isLoadingMore) return;
    state = UserSearchState(
      query: now.query,
      people: now.people,
      next: now.next,
      isLoadingMore: true,
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final version = ++_version;
    final UserSearchState(:query, :people, :next) = state;
    try {
      final page = await ref
          .read(userSearchRepositoryProvider)
          .search(
            query,
            phone: phoneFromQuery(
              query,
              ownPhone: ref.read(authProvider).user?.phone ?? '',
            ),
            after: next,
          );
      if (!ref.mounted || version != _version) return;
      final known = {for (final person in people) person.user.id};
      state = UserSearchState(
        query: query,
        // Someone who renamed themselves in between could come twice.
        people: [
          ...people,
          for (final person in page.people)
            if (known.add(person.user.id)) person,
        ],
        next: page.next,
      );
    } on AppException catch (error) {
      if (!ref.mounted || version != _version) return;
      state = UserSearchState(
        query: query,
        people: people,
        next: next,
        error: error.type,
      );
    }
  }
}
