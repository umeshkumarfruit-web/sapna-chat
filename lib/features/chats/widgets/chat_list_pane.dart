import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/chat_model.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../home/widgets/home_app_bar.dart';
import '../../messages/widgets/message_results.dart';
import '../controllers/chats_controller.dart';
import 'chat_tile.dart';
import 'online_strip.dart';

enum ChatFilter { all, unread }

/// Search, online people and conversations.
class ChatListPane extends ConsumerStatefulWidget {
  const ChatListPane({this.selectedChatId, super.key});

  final String? selectedChatId;

  @override
  ConsumerState<ChatListPane> createState() => _ChatListPaneState();
}

class _ChatListPaneState extends ConsumerState<ChatListPane> {
  final _searchFocus = FocusNode();
  String _query = '';
  ChatFilter _filter = ChatFilter.all;

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  bool _matches(ChatModel chat) {
    final passes = switch (_filter) {
      ChatFilter.all => true,
      ChatFilter.unread => chat.unreadCount > 0,
    };
    if (!passes) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return chat.title.toLowerCase().contains(q) || chat.peer.matches(q);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      HomeAppBar(onSearch: _searchFocus.requestFocus),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: SearchField(
          hint: 'Search chats and messages',
          focusNode: _searchFocus,
          onChanged: (value) => setState(() => _query = value),
        ),
      ),
      Expanded(
        child: AsyncView(
          value: ref.watch(chatsProvider),
          errorMessage: 'Your chats could not be loaded.',
          onRetry: () => ref.invalidate(chatsProvider),
          builder: (_) => _buildList(),
        ),
      ),
    ],
  );

  Widget _buildList() {
    final all = ref.watch(chatRowsProvider(false));
    final archived = ref.watch(chatRowsProvider(true)).length;
    final isSearching = _query.trim().isNotEmpty;
    final rows = [
      ...all,
      // Search also looks in the archive.
      if (isSearching) ...ref.watch(chatRowsProvider(true)),
    ].where(_matches).toList();
    final pinned = rows.where((chat) => chat.isPinned).toList();
    final recent = rows.where((chat) => !chat.isPinned).toList();
    final browsing = _query.isEmpty && _filter == ChatFilter.all;

    ChatTile tile(ChatModel chat) => ChatTile(
      key: ValueKey(chat.id),
      chat: chat,
      isSelected: chat.id == widget.selectedChatId,
    );

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_query.isEmpty) const SliverToBoxAdapter(child: OnlineStrip()),
        SliverToBoxAdapter(child: _filters()),
        // At the top, also when every chat is in the archive.
        if (browsing && archived > 0)
          SliverToBoxAdapter(child: _archivedRow(archived)),
        if (rows.isEmpty && !isSearching)
          SliverFillRemaining(hasScrollBody: false, child: _empty(browsing))
        else ...[
          if (pinned.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHeader('Pinned')),
            SliverList.list(children: [for (final row in pinned) tile(row)]),
          ],
          if (recent.isNotEmpty) ...[
            if (pinned.isNotEmpty)
              const SliverToBoxAdapter(child: SectionHeader('Recent')),
            SliverList.builder(
              itemCount: recent.length,
              itemBuilder: (_, i) => tile(recent[i]),
            ),
          ],
          if (isSearching) ...[
            const SliverToBoxAdapter(child: SectionHeader('Messages')),
            MessageResultsSliver(
              query: (text: _query, chatId: null),
              onOpen: (message) => context.go(
                AppRoutes.chat(message.conversationId, message: message.seq),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ],
    );
  }

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    child: Row(
      spacing: 8,
      children: [
        for (final (filter, label) in const [
          (ChatFilter.all, 'All'),
          (ChatFilter.unread, 'Unread'),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _filter == filter,
            labelStyle: context.text.labelMedium?.copyWith(
              color: _filter == filter
                  ? context.palette.accentText
                  : context.palette.textSecondary,
            ),
            onSelected: (_) => setState(() => _filter = filter),
          ),
      ],
    ),
  );

  Widget _empty(bool browsing) => EmptyState(
    size: 140,
    title: browsing ? 'No chats yet' : 'No matches',
    message: browsing
        ? 'Say hello to someone from your contacts.'
        : 'There is nothing in this filter right now.',
    action: browsing
        ? OutlinedButton(
            onPressed: () => context.go(AppRoutes.contacts),
            child: const Text('Open contacts'),
          )
        : null,
  );

  Widget _archivedRow(int count) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 30),
    leading: const Icon(Icons.archive_outlined),
    title: Text('Archived', style: context.text.titleSmall),
    trailing: Text('$count', style: context.text.bodySmall),
    onTap: () => context.push(AppRoutes.archived),
  );
}
