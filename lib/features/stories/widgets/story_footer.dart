import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/pressable.dart';

/// Caption, then reply and like for friends, or the viewer count for me.
class StoryFooter extends StatefulWidget {
  const StoryFooter({
    required this.story,
    required this.isMine,
    required this.userName,
    required this.replyFocus,
    required this.onReply,
    required this.onLike,
    required this.onViewers,
    super.key,
  });

  final StoryModel story;
  final bool isMine;
  final String userName;
  final FocusNode replyFocus;
  final ValueChanged<String> onReply;
  final VoidCallback onLike;
  final VoidCallback onViewers;

  @override
  State<StoryFooter> createState() => _StoryFooterState();
}

class _StoryFooterState extends State<StoryFooter> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _send() {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    _reply.clear();
    widget.replyFocus.unfocus();
    widget.onReply(text);
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final views = story.viewers.length;
    final likes = story.viewers.where((v) => v.hasLiked).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 10, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (story.isPhoto && story.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                story.text,
                textAlign: TextAlign.center,
                style: context.text.titleMedium?.copyWith(color: Colors.white),
              ),
            ),
          if (widget.isMine)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: widget.onViewers,
              icon: const Icon(Icons.visibility_outlined),
              label: Text(
                [
                  views == 1 ? '1 view' : '$views views',
                  if (likes > 0) likes == 1 ? '1 like' : '$likes likes',
                ].join(' · '),
              ),
            )
          else
            Row(
              spacing: 4,
              children: [
                Expanded(child: _replyField(context)),
                Pressable(
                  scale: 0.78,
                  child: IconButton(
                    tooltip: story.isLiked ? 'Unlike' : 'Like',
                    iconSize: 29,
                    color: story.isLiked ? AppColors.primary : Colors.white,
                    icon: Icon(
                      story.isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                    ),
                    onPressed: widget.onLike,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _replyField(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(26),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: _reply,
      focusNode: widget.replyFocus,
      onSubmitted: (_) => _send(),
      textInputAction: TextInputAction.send,
      cursorColor: Colors.white,
      style: context.text.bodyMedium?.copyWith(color: Colors.white),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.black38,
        hintText: 'Reply to ${widget.userName}',
        hintStyle: context.text.bodyMedium?.copyWith(color: Colors.white),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        enabledBorder: border(Colors.white60),
        focusedBorder: border(Colors.white),
        suffixIcon: IconButton(
          tooltip: 'Send reply',
          color: Colors.white,
          icon: const Icon(Icons.send_rounded, size: 21),
          onPressed: _send,
        ),
      ),
    );
  }
}
