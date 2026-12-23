import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../models/contact_model.dart';
import '../../../models/user_model.dart';

/// Reads the rows that the connection and search functions share.
List<ContactModel> contactsFromRows(
  SupabaseClient client,
  List<dynamic> rows, {
  ContactStatus? status,
}) {
  final avatars = client.storage.from(SupabaseConfig.avatarsBucket);
  return [
    for (final row in rows.cast<Map<String, dynamic>>())
      ContactModel(
        user: UserModel(
          id: row['id'] as String,
          name: row['display_name'] as String? ?? '',
          username: row['username'] as String? ?? '',
          // The server never sends other people's numbers.
          phone: '',
          about: row['bio'] as String? ?? '',
          avatar: switch (row['avatar_path']) {
            final String path => avatars.getPublicUrl(path),
            _ => '',
          },
        ),
        status: status ?? ContactStatus.parse(row['relationship']),
        requestId: row['request_id'] as String?,
        canSeePresence: row['can_see_presence'] == true,
        since: switch (row['since'] ?? row['blocked_at']) {
          final String time => DateTime.parse(time).toLocal(),
          _ => null,
        },
      ),
  ];
}

int byName(ContactModel a, ContactModel b) =>
    a.user.name.toLowerCase().compareTo(b.user.name.toLowerCase());
