import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/app_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../../services/supabase_service.dart';
import '../../contacts/data/contact_rows.dart';

/// Where the next page starts.
@immutable
class SearchCursor {
  const SearchCursor({required this.rank, required this.username});

  final int rank;
  final String username;
}

@immutable
class SearchPage {
  const SearchPage({required this.people, this.next});

  final List<ContactModel> people;

  /// Null on the last page.
  final SearchCursor? next;
}

abstract interface class UserSearchRepository {
  /// Finds people by username or name, and by [phone] when it is their whole
  /// number and they allow that. Best matches come first.
  Future<SearchPage> search(String query, {String? phone, SearchCursor? after});
}

final userSearchRepositoryProvider = Provider<UserSearchRepository>(
  (ref) => SupabaseUserSearchRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseUserSearchRepository implements UserSearchRepository {
  const SupabaseUserSearchRepository(
    this._client, {
    this.pageSize = AppConfig.searchPageSize,
  });

  final SupabaseClient _client;
  final int pageSize;

  @override
  Future<SearchPage> search(
    String query, {
    String? phone,
    SearchCursor? after,
  }) => guardRequest(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'search_users',
      params: {
        'p_query': query,
        'p_phone': phone,
        'p_limit': pageSize,
        'p_after_rank': after?.rank,
        'p_after_username': after?.username,
      },
    );
    final last = rows.lastOrNull as Map<String, dynamic>?;
    return SearchPage(
      people: contactsFromRows(_client, rows),
      next: last == null || rows.length < pageSize
          ? null
          : SearchCursor(
              rank: last['match_rank'] as int,
              username: last['username'] as String,
            ),
    );
  });
}
