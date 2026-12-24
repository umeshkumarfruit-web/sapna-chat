import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import 'story_canvas.dart';

/// The story above a message that answers it.
class StoryQuoteBox extends StatelessWidget {
  const StoryQuoteBox({
    required this.title,
    required this.quote,
    this.onTap,
    super.key,
  });

  final String title;
  final StoryQuote quote;

  /// Opens the story.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final story = quote.story;
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 7),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium?.copyWith(
                          color: context.palette.accentText,
                        ),
                      ),
                      Text(
                        story?.summary ?? 'This story has ended',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: context.palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (story != null)
                SizedBox(
                  width: 46,
                  height: 62,
                  child: StoryCanvas(
                    story: story,
                    isThumbnail: true,
                    words: false,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
