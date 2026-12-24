import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/app_avatar.dart';

/// Who watched a story of mine, and who liked it.
Future<void> showViewersSheet(
  BuildContext context,
  List<StoryViewer> viewers,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _ViewersSheet(viewers: viewers),
);

class _ViewersSheet extends StatelessWidget {
  const _ViewersSheet({required this.viewers});

  final List<StoryViewer> viewers;

  @override
  Widget build(BuildContext context) {
    final likes = viewers.where((v) => v.hasLiked).length;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                [
                  'Viewed by ${viewers.length}',
                  if (likes > 0) 'liked by $likes',
                ].join(', '),
                style: context.text.titleLarge,
              ),
            ),
            if (viewers.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Text('Friends who watch this story will appear here.'),
              ),
            for (final viewer in viewers)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: AppAvatar.user(
                  viewer.user,
                  size: 44,
                  showStatus: false,
                ),
                title: Text(viewer.user.name),
                subtitle: Text(DateLabels.ago(viewer.viewedAt)),
                trailing: viewer.hasLiked
                    ? const Icon(
                        Icons.favorite_rounded,
                        color: AppColors.primary,
                        semanticLabel: 'Liked',
                      )
                    : null,
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
