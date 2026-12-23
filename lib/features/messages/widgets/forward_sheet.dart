import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_button.dart';
import '../../chats/controllers/chats_controller.dart';

/// Returns the ids of the chosen chats.
Future<Set<String>?> showForwardSheet(BuildContext context) =>
    showModalBottomSheet<Set<String>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _ForwardSheet(),
    );

class _ForwardSheet extends ConsumerStatefulWidget {
  const _ForwardSheet();

  @override
  ConsumerState<_ForwardSheet> createState() => _ForwardSheetState();
}

class _ForwardSheetState extends ConsumerState<_ForwardSheet> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    final rows = [
      ...ref.watch(chatRowsProvider(false)),
      ...ref.watch(chatRowsProvider(true)),
    ].where((chat) => chat.canWrite);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Forward to', style: context.text.titleLarge),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final chat in rows)
                    CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      secondary: AppAvatar(image: chat.peer.avatar, size: 42),
                      title: Text(chat.title),
                      value: _selected.contains(chat.id),
                      onChanged: (checked) => setState(
                        () => checked ?? false
                            ? _selected.add(chat.id)
                            : _selected.remove(chat.id),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: AppButton(
                label: _selected.isEmpty
                    ? 'Choose a chat'
                    : 'Forward to ${_selected.length}',
                onPressed: _selected.isEmpty
                    ? null
                    : () => Navigator.pop(context, _selected),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
