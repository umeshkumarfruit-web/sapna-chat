import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../home/widgets/home_app_bar.dart';
import '../controllers/calls_controller.dart';
import '../widgets/call_tile.dart';

class CallsScreen extends ConsumerStatefulWidget {
  const CallsScreen({super.key});

  @override
  ConsumerState<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends ConsumerState<CallsScreen> {
  CallDirection? _filter;
  bool _searching = false;
  String _query = '';

  Future<void> _clear() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Clear call history?',
      message: 'The sample calls come back when you restart the app.',
      action: 'Clear',
      destructive: true,
    );
    if (ok) ref.read(callsProvider.notifier).clear();
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _query = '';
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: HomeAppBar(
      title: 'Calls',
      onSearch: _toggleSearch,
      menu: [
        (
          label: 'Preview incoming audio call',
          onTap: () => context.push(
            AppRoutes.call('kabir', CallType.audio, incoming: true),
          ),
        ),
        (
          label: 'Preview incoming video call',
          onTap: () => context.push(
            AppRoutes.call('ananya', CallType.video, incoming: true),
          ),
        ),
        (label: 'Clear call history', onTap: _clear),
      ],
    ),
    body: Column(
      children: [
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SearchField(
              hint: 'Search calls by name',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        _filters(),
        Expanded(
          child: AsyncView(
            value: ref.watch(callsProvider),
            errorMessage: 'Your calls could not be loaded.',
            onRetry: () => ref.invalidate(callsProvider),
            builder: _list,
          ),
        ),
      ],
    ),
  );

  Widget _filters() => SizedBox(
    height: 56,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final (filter, label) in const [
          (null, 'All'),
          (CallDirection.incoming, 'Incoming'),
          (CallDirection.outgoing, 'Outgoing'),
          (CallDirection.missed, 'Missed'),
        ])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: _filter == filter,
              labelStyle: context.text.labelMedium?.copyWith(
                color: _filter == filter
                    ? context.palette.accentText
                    : context.palette.textSecondary,
              ),
              onSelected: (_) => setState(() => _filter = filter),
            ),
          ),
      ],
    ),
  );

  Widget _list(List<CallModel> calls) {
    final users = ref.watch(usersProvider);
    final visible = [
      for (final call in calls)
        if ((_filter == null || call.direction == _filter) &&
            (users[call.userId]?.matches(_query) ?? false))
          call,
    ];
    if (visible.isEmpty) {
      return EmptyState(
        title: calls.isEmpty ? 'No calls yet' : 'No matching calls',
        message: calls.isEmpty
            ? 'Start one from any chat or contact.'
            : 'Try another name or filter.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: visible.length,
      itemBuilder: (_, i) {
        final call = visible[i];
        final day = DateLabels.day(call.startedAt);
        final isNewDay =
            i == 0 || DateLabels.day(visible[i - 1].startedAt) != day;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isNewDay) SectionHeader(day),
            CallTile(call: call, user: users[call.userId]!),
          ],
        );
      },
    );
  }
}
