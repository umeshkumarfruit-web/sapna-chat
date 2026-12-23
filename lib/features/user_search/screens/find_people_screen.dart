import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../contacts/controllers/contacts_controller.dart';
import '../../contacts/widgets/user_grid.dart';
import '../data/phone_query.dart';
import '../providers/user_search_provider.dart';

/// Finds anyone on Sapna Chat by username, name or mobile number.
class FindPeopleScreen extends ConsumerStatefulWidget {
  const FindPeopleScreen({super.key});

  @override
  ConsumerState<FindPeopleScreen> createState() => _FindPeopleScreenState();
}

class _FindPeopleScreenState extends ConsumerState<FindPeopleScreen> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const AppBackButton(fallback: AppRoutes.contacts),
      title: const Text('Find people'),
    ),
    body: CenteredPage(
      maxWidth: Breakpoints.twoPane + 160,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchField(
              hint: ref.watch(phoneLoginProvider)
                  ? 'Username, name or mobile number'
                  : 'Username or name',
              focusNode: _focus,
              onChanged: ref.read(userSearchProvider.notifier).setQuery,
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              child: _content(ref.watch(userSearchProvider)),
            ),
          ),
        ],
      ),
    ),
  );

  void _loadMore() {
    if (mounted) ref.read(userSearchProvider.notifier).loadMore();
  }

  Widget _content(UserSearchState search) {
    final connections = ref.watch(connectionsByIdProvider);
    final people = [
      for (final person in search.people)
        if (person.updatedFrom(connections) case final now
            when now.status != ContactStatus.blocked)
          now,
    ];
    // Everyone on this page was blocked meanwhile. The next may have others.
    final skipPage =
        people.isEmpty && search.next != null && search.error == null;
    if (skipPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
    }
    if (search.isLoading || skipPage) {
      return const SingleChildScrollView(
        key: ValueKey('loading'),
        physics: NeverScrollableScrollPhysics(),
        child: SkeletonList(),
      );
    }
    if (search.query.replaceFirst('@', '').length <
        UserSearchController.minLength) {
      return EmptyState(
        key: const ValueKey('start'),
        title: 'Who are you looking for?',
        message:
            'Type at least 2 letters of a username or name.'
            '${ref.watch(phoneLoginProvider) ? ' A mobile number works when '
                      'its owner allows it.' : ''}',
      );
    }
    if (search.people.isEmpty && search.error != null) {
      return ErrorState(
        key: const ValueKey('error'),
        message: search.error!.message,
        onRetry: ref.read(userSearchProvider.notifier).retry,
      );
    }
    if (people.isEmpty && search.next == null) {
      final isPhone =
          phoneFromQuery(
            search.query,
            ownPhone: ref.read(authProvider).user?.phone ?? '',
          ) !=
          null;
      return EmptyState(
        key: const ValueKey('empty'),
        title: 'Nobody found',
        message: isPhone
            ? 'Nobody with this number can be found. Its owner may not allow '
                  'it: ask for their username instead.'
            : 'Nobody matches "${search.query}". Check the spelling.',
      );
    }
    return CustomScrollView(
      key: ValueKey('results ${search.query}'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        const SliverToBoxAdapter(child: SectionHeader('People')),
        SliverUserGrid(people: people, onNearEnd: _loadMore),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Center(
              child: search.next == null
                  ? null
                  : search.error != null
                  ? OutlinedButton(
                      onPressed: ref.read(userSearchProvider.notifier).retry,
                      child: const Text('Load more'),
                    )
                  : const CircularProgressIndicator(
                      semanticsLabel: 'Loading more',
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
