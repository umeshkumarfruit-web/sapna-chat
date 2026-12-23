import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../widgets/chat_list_pane.dart';

/// Wide screens: list beside conversation. Phones: whichever is on top.
class ChatsLayout extends StatelessWidget {
  const ChatsLayout({required this.child, this.selectedChatId, super.key});

  final Widget child;
  final String? selectedChatId;

  @override
  Widget build(BuildContext context) {
    if (context.isCompact) return child;
    final width = MediaQuery.sizeOf(context).width;
    return Row(
      children: [
        SizedBox(
          width: (width * 0.34).clamp(300.0, 400.0),
          child: Material(
            color: context.theme.scaffoldBackgroundColor,
            child: ChatListPane(selectedChatId: selectedChatId),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: ClipRect(child: child)),
      ],
    );
  }
}
