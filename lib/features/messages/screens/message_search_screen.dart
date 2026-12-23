import 'package:material_ui/material_ui.dart';

import '../../../models/message_model.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/search_field.dart';
import '../widgets/message_results.dart';

/// Searches one conversation. Returns the chosen message.
Future<MessageModel?> showMessageSearch(BuildContext context, String chatId) =>
    Navigator.of(context, rootNavigator: true).push<MessageModel>(
      MaterialPageRoute(builder: (_) => MessageSearchScreen(chatId: chatId)),
    );

class MessageSearchScreen extends StatefulWidget {
  const MessageSearchScreen({required this.chatId, super.key});

  final String chatId;

  @override
  State<MessageSearchScreen> createState() => _MessageSearchScreenState();
}

class _MessageSearchScreenState extends State<MessageSearchScreen> {
  String _text = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const AppBackButton(),
      title: const Text('Search messages'),
    ),
    body: CenteredPage(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchField(
              hint: 'Search this chat',
              onChanged: (text) => setState(() => _text = text),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (_text.trim().isNotEmpty)
                  MessageResultsSliver(
                    query: (text: _text, chatId: widget.chatId),
                    onOpen: (message) => Navigator.pop(context, message),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
