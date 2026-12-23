import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../home/widgets/home_app_bar.dart';
import '../controllers/contacts_controller.dart';
import '../widgets/user_card.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final _searchFocus = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingRequestsProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: HomeAppBar(
          title: 'Contacts',
          onSearch: _searchFocus.requestFocus,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SearchField(
                hint: 'Name, @username or mobile number',
                focusNode: _searchFocus,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (_query.isEmpty)
              TabBar(
                tabs: [
                  const Tab(text: 'My contacts'),
                  Tab(text: pending > 0 ? 'Requests ($pending)' : 'Requests'),
                  const Tab(text: 'Sent'),
                ],
              ),
            Expanded(
              child: AsyncView(
                value: ref.watch(contactsProvider),
                errorMessage: 'Your contacts could not be loaded.',
                onRetry: () => ref.invalidate(contactsProvider),
                builder: _query.isEmpty ? _tabs : _results,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(List<ContactModel> contacts) {
    final matches = contacts.where((c) => c.user.matches(_query)).toList();
    return matches.isEmpty
        ? EmptyState(
            title: 'Nobody found',
            message:
                'No sample user matches "$_query". Searching everyone on '
                'Sapna Chat needs the backend.',
          )
        : _CardList(sections: [('Results', matches)]);
  }

  Widget _tabs(List<ContactModel> contacts) {
    List<ContactModel> having(ContactStatus status) =>
        contacts.where((c) => c.status == status).toList();
    final friends = having(ContactStatus.friend);
    final received = having(ContactStatus.requestReceived);
    final sent = having(ContactStatus.requestSent);
    final suggested = having(ContactStatus.none);
    return TabBarView(
      children: [
        _CardList(
          sections: [
            ('Online', friends.where((c) => c.user.isOnline).toList()),
            ('Offline', friends.where((c) => !c.user.isOnline).toList()),
            ('People you may know', suggested),
          ],
        ),
        received.isEmpty
            ? const EmptyState(
                title: 'No pending requests',
                message: 'New friend requests will wait here for you.',
              )
            : _CardList(sections: [('Pending friend requests', received)]),
        sent.isEmpty
            ? const EmptyState(
                title: 'No sent requests',
                message: 'Requests you send stay here until they are accepted.',
              )
            : _CardList(sections: [('Waiting for a reply', sent)]),
      ],
    );
  }
}

/// One column on phones, more when there is room.
class _CardList extends StatelessWidget {
  const _CardList({required this.sections});

  final List<(String, List<ContactModel>)> sections;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      for (final (title, contacts) in sections)
        if (contacts.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(title, count: contacts.length),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: context.isCompact ? 700 : 440,
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(1) > 1.2
                    ? 112
                    : 86,
                mainAxisSpacing: 10,
                crossAxisSpacing: 12,
              ),
              itemCount: contacts.length,
              itemBuilder: (_, i) => UserCard(
                key: ValueKey(contacts[i].user.id),
                contact: contacts[i],
              ),
            ),
          ),
        ],
      const SliverToBoxAdapter(child: SizedBox(height: 32)),
    ],
  );
}
