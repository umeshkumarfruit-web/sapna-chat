import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../home/widgets/home_app_bar.dart';
import '../controllers/chats_controller.dart';
import 'chat_tile.dart';
import 'online_strip.dart';

enum ChatFilter { all, unread, groups }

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

  bool _matches(ChatRow row) {
    final passes = switch (_filter) {
      ChatFilter.all => true,
      ChatFilter.unread => row.chat.unreadCount > 0,
      ChatFilter.groups => row.chat.isGroup,
    };
    if (!passes) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final users = ref.read(usersProvider);
    return row.chat.title.toLowerCase().contains(q) ||
        (row.last?.summary.toLowerCase().contains(q) ?? false) ||
        (!row.chat.isGroup &&
            (users[row.chat.memberIds.first]?.matches(q) ?? false));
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
    final rows = all.where(_matches).toList();
    final pinned = rows.where((r) => r.chat.isPinned).toList();
    final recent = rows.where((r) => !r.chat.isPinned).toList();
    final browsing = _query.isEmpty && _filter == ChatFilter.all;

    ChatTile tile(ChatRow row) => ChatTile(
      key: ValueKey(row.chat.id),
      row: row,
      isSelected: row.chat.id == widget.selectedChatId,
    );

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_query.isEmpty) const SliverToBoxAdapter(child: OnlineStrip()),
        SliverToBoxAdapter(child: _filters()),
        if (rows.isEmpty)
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
          if (browsing && archived > 0)
            SliverToBoxAdapter(child: _archivedRow(archived)),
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
          (ChatFilter.groups, 'Groups'),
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
        : _query.isEmpty
        ? 'There is nothing in this filter right now.'
        : 'No chat or message matches "$_query".',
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
