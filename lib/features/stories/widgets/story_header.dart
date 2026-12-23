import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';

class StoryHeader extends StatelessWidget {
  const StoryHeader({
    required this.user,
    required this.isMine,
    required this.postedAt,
    required this.count,
    required this.index,
    required this.progress,
    required this.onClose,
    required this.onMore,
    super.key,
  });

  final UserModel user;
  final bool isMine;
  final DateTime postedAt;
  final int count;
  final int index;
  final Animation<double> progress;
  final VoidCallback onClose;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            label: 'Story ${index + 1} of $count',
            child: Row(
              spacing: 5,
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: AnimatedBuilder(
                        animation: progress,
                        builder: (_, _) => LinearProgressIndicator(
                          minHeight: 3.5,
                          color: Colors.white,
                          backgroundColor: Colors.white38,
                          value: i < index
                              ? 1
                              : i == index
                              ? progress.value
                              : 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            AppAvatar.user(user, size: 40, showStatus: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMine ? 'My story' : user.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    DateLabels.ago(postedAt),
                    style: context.text.labelSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'More options',
              color: Colors.white,
              icon: const Icon(Icons.more_horiz_rounded),
              onPressed: onMore,
            ),
            IconButton(
              tooltip: 'Close',
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: onClose,
            ),
          ],
        ),
      ],
    ),
  );
}
