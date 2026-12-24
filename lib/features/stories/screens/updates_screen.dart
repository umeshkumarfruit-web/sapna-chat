import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/story_ring.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../home/widgets/home_app_bar.dart';
import '../controllers/stories_controller.dart';
import '../widgets/my_story_tile.dart';
import '../widgets/story_card.dart';
import '../widgets/story_row.dart';

class UpdatesScreen extends ConsumerWidget {
  const UpdatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const HomeAppBar(title: 'Updates'),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => context.push(AppRoutes.storyCreate),
      icon: const Icon(Icons.add_a_photo_outlined),
      label: const Text('Add story'),
    ),
    body: AsyncView(
      value: ref.watch(storiesProvider),
      errorMessage: 'Stories could not be loaded.',
      onRetry: () => ref.invalidate(storiesProvider),
      builder: (groups) => _Stories(groups: groups),
    ),
  );
}

class _Stories extends ConsumerWidget {
  const _Stories({required this.groups});

  final List<StoryGroup> groups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(userIdProvider);
    final mine = groups.where((g) => g.user.id == me).firstOrNull;
    final others = [
      for (final g in groups)
        if (g.user.id != me && g.stories.isNotEmpty) g,
    ];
    final recent = others.where((g) => !g.isViewed).toList();
    final viewed = others.where((g) => g.isViewed).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: MyStoryTile(stories: mine?.stories ?? const []),
        ),
        if (recent.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader('Recent updates', count: recent.length),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 210,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemCount: recent.length,
              itemBuilder: (_, i) => StoryCard(group: recent[i]),
            ),
          ),
        ],
        if (viewed.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader('Viewed updates', count: viewed.length),
          ),
          SliverList.builder(
            itemCount: viewed.length,
            itemBuilder: (_, i) {
              final group = viewed[i];
              final user = group.user;
              return StoryRow(
                avatar: StoryRing(
                  size: 56,
                  total: group.stories.length,
                  seen: group.seenCount,
                  child: AppAvatar.user(user, size: 45, showStatus: false),
                ),
                title: user.name,
                subtitle: DateLabels.ago(group.stories.last.postedAt),
                onTap: () => context.push(AppRoutes.story(user.id)),
              );
            },
          ),
        ],
        if (others.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              size: 140,
              title: 'No stories from friends',
              message: 'Their stories appear here for 24 hours.',
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}
