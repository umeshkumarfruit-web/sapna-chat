import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';

Future<void> showViewersSheet(BuildContext context, List<String> viewerIds) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ViewersSheet(viewerIds: viewerIds),
    );

class _ViewersSheet extends ConsumerWidget {
  const _ViewersSheet({required this.viewerIds});

  final List<String> viewerIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Viewed by ${viewerIds.length}',
                style: context.text.titleLarge,
              ),
            ),
            if (viewerIds.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Text('Friends who watch this story will appear here.'),
              ),
            for (final user in viewerIds.map((id) => users[id]).nonNulls)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: AppAvatar.user(user, size: 44),
                title: Text(user.name),
                subtitle: Text('@${user.username}'),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
