import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {this.count, this.trailing, super.key});

  final String title;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: title,
                children: [
                  if (count != null)
                    TextSpan(
                      text: '  $count',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                ],
              ),
              style: context.text.titleSmall,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}
