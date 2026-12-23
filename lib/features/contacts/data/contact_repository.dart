import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../../services/supabase_service.dart';
import 'contact_rows.dart';

abstract interface class ContactRepository {
  /// Friends and open requests, both directions, sorted by name.
  Future<List<ContactModel>> fetchAll();

  /// Anyone's profile, or null when there is nobody to show.
  Future<ContactModel?> fetchProfile(String userId);

  Future<void> removeFriend(String userId);

  /// Fires when [userId]'s connections changed, and after every (re)connect,
  /// because changes may have been missed in between.
  Stream<void> changes(String userId);
}

final contactRepositoryProvider = Provider<ContactRepository>(
  (ref) => SupabaseContactRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseContactRepository implements ContactRepository {
  const SupabaseContactRepository(this._client);

  static const int _pageSize = 500;
  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
  );

  final SupabaseClient _client;

  @override
  Future<List<ContactModel>> fetchAll() => guardRequest(() async {
    // In pages, because the API cuts long answers without saying so.
    final contacts = <ContactModel>[];
    while (true) {
      final rows = await _client
          .rpc<List<dynamic>>('get_connections')
          .order('id', ascending: true)
          .range(contacts.length, contacts.length + _pageSize - 1);
      contacts.addAll(contactsFromRows(_client, rows));
      if (rows.length < _pageSize) break;
    }
    return contacts..sort(byName);
  });

  @override
  Future<ContactModel?> fetchProfile(String userId) async {
    // Addresses can be typed by hand. The database would refuse these.
    if (!_uuid.hasMatch(userId)) return null;
    return guardRequest(() async {
      final rows = await _client.rpc<List<dynamic>>(
        'get_user_profile',
        params: {'target': userId},
      );
      return contactsFromRows(_client, rows).firstOrNull;
    });
  }

  @override
  Future<void> removeFriend(String userId) => guardRequest(
    () => _client.rpc<void>('remove_friend', params: {'target': userId}),
  );

  @override
  Stream<void> changes(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<void> controller;
    void emit() {
      if (!controller.isClosed) controller.add(null);
    }

    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel(
              'connections:$userId',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(event: 'changed', callback: (_) => emit())
            .subscribe((status, _) {
              if (status == RealtimeSubscribeStatus.subscribed) emit();
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }
}
