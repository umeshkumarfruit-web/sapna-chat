import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/app_image.dart';

/// Paints a story: a photo, or words on a gradient. Thumbnails reuse it.
class StoryCanvas extends StatelessWidget {
  const StoryCanvas({required this.story, this.isThumbnail = false, super.key});

  final StoryModel story;
  final bool isThumbnail;

  @override
  Widget build(BuildContext context) {
    if (story.isPhoto) {
      return SizedBox.expand(
        child: AppImage(source: story.imageAsset, bytes: story.imageBytes),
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
        story.text,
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
