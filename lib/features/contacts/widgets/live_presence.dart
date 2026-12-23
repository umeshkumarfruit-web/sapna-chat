import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../presence/providers/presence_provider.dart';

/// False for everyone who does not share it, without asking the server.
bool _isOnline(WidgetRef ref, ContactModel contact) =>
    contact.canSeePresence &&
    (ref.watch(userOnlineProvider(contact.user.id)).value ?? false);

/// A profile picture with a live online dot.
class ContactAvatar extends ConsumerWidget {
  const ContactAvatar({required this.contact, this.size = 52, super.key});

  final ContactModel contact;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppAvatar(
    image: contact.user.avatar,
    size: size,
    isOnline: _isOnline(ref, contact),
  );
}

/// "Online", or when they were last here. Empty when they keep it private.
class PresenceText extends ConsumerWidget {
  const PresenceText({
    required this.contact,
    this.showLastSeen = false,
    this.style,
    super.key,
  });

  final ContactModel contact;

  /// Costs one request per person, so lists leave it off.
  final bool showLastSeen;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!contact.canSeePresence) return const SizedBox.shrink();
    final online = _isOnline(ref, contact);
    final lastSeen = showLastSeen && !online
        ? ref.watch(lastSeenProvider(contact.user.id)).value
        : null;
    return Text(
      online ? 'Online' : DateLabels.lastSeen(lastSeen),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (style ?? context.text.labelSmall)?.copyWith(
        color: online
            ? context.palette.accentText
            : context.palette.textSecondary,
      ),
    );
  }
}
