import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/app_image.dart';
import '../data/story_repository.dart';

/// Paints a story: a photo, or words on a gradient. Thumbnails reuse it.
class StoryCanvas extends ConsumerWidget {
  const StoryCanvas({
    required this.story,
    this.isThumbnail = false,
    this.words = true,
    super.key,
  });

  final StoryModel story;
  final bool isThumbnail;

  /// Off where the picture is too small for words.
  final bool words;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (story.path case final path?) {
      return SizedBox.expand(
        child: switch (ref.watch(storyLinkProvider(path))) {
          AsyncData(:final value) => AppImage(source: value, cacheKey: path),
          AsyncError() => const AppImage(),
          _ => ColoredBox(color: context.palette.shimmerBase),
        },
      );
    }
    final gradients = AppColors.storyGradients;
    return Container(
      alignment: Alignment.center,
      padding: EdgeInsets.all(isThumbnail ? 10 : 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradients[story.gradient % gradients.length],
        ),
      ),
      child: Text(
        words ? story.text : '',
        textAlign: TextAlign.center,
        maxLines: isThumbnail ? 4 : 12,
        overflow: TextOverflow.ellipsis,
        style: context.text.displaySmall?.copyWith(
          color: Colors.white,
          fontSize: isThumbnail ? 13 : 32,
          letterSpacing: isThumbnail ? 0 : null,
        ),
      ),
    );
  }
}
