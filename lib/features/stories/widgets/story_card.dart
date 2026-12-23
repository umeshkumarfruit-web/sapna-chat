import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/story_model.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/story_ring.dart';
import 'story_canvas.dart';

/// Thumbnail of a friend's next unseen story.
class StoryCard extends StatelessWidget {
  const StoryCard({required this.group, required this.user, super.key});

  final StoryGroup group;
  final UserModel user;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label:
        'Story by ${user.name}, ${DateLabels.ago(group.stories.last.postedAt)}',
    excludeSemantics: true,
    child: Pressable(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          fit: StackFit.expand,
          children: [
            StoryCanvas(
              story: group.stories[group.firstUnseen],
              isThumbnail: true,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.5, 1],
                  colors: [Color(0x00000000), Color(0xB3000000)],
                ),
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: StoryRing(
                  size: 50,
                  total: group.stories.length,
                  seen: group.seenCount,
                  child: AppAvatar.user(user, size: 39, showStatus: false),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    DateLabels.ago(group.stories.last.postedAt),
                    style: context.text.labelSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => context.push(AppRoutes.story(user.id)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
