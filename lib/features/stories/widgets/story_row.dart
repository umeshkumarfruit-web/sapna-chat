import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';

/// Ringed avatar, title and subtitle. ListTile would squash the ring.
class StoryRow extends StatelessWidget {
  const StoryRow({
    required this.avatar,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final Widget avatar;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        spacing: 14,
        children: [
          avatar,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: context.text.titleMedium),
                Text(subtitle, style: context.text.bodySmall),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}
