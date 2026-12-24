import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/story_ring.dart';
import 'story_row.dart';

class MyStoryTile extends ConsumerWidget {
  const MyStoryTile({required this.stories, super.key});

  final List<StoryModel> stories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final hasStory = stories.isNotEmpty;
    final viewers = {
      for (final s in stories)
        for (final v in s.viewers) v.user.id,
    }.length;
    return StoryRow(
      avatar: SizedBox.square(
        dimension: 64,
        child: Stack(
          children: [
            StoryRing(
              size: 64,
              total: stories.length,
              seen: 0,
              child: AppAvatar.user(me, size: 53, showStatus: false),
            ),
            if (!hasStory)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.theme.scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
      title: 'My story',
      subtitle: hasStory
          ? '${stories.length} ${stories.length == 1 ? 'story' : 'stories'} · '
                '${DateLabels.ago(stories.last.postedAt)}'
                '${viewers == 0 ? '' : ' · seen by $viewers'}'
          : 'Tap to share a photo or a thought',
      trailing: IconButton.filledTonal(
        tooltip: 'Add story',
        icon: const Icon(Icons.add_rounded),
        onPressed: () => context.push(AppRoutes.storyCreate),
      ),
      onTap: () => context.push(
        hasStory ? AppRoutes.story(me.id) : AppRoutes.storyCreate,
      ),
    );
  }
}
