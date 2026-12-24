import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../friend_requests/providers/friend_requests_provider.dart';
import '../../friend_requests/widgets/request_list.dart';
import '../../home/widgets/home_app_bar.dart';
import '../controllers/contacts_controller.dart';
import '../widgets/user_grid.dart';

/// My contacts, incoming requests and sent requests.
class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incoming = ref.watch(incomingRequestsProvider);
    final sent = ref.watch(sentRequestsProvider);
    String label(String name, int count) => count > 0 ? '$name ($count)' : name;
    void findPeople() => context.push(AppRoutes.findPeople);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: HomeAppBar(title: 'Contacts', onSearch: findPeople),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'find-people',
          onPressed: findPeople,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Find people'),
        ),
        body: Column(
          children: [
            TabBar(
              tabs: [
                const Tab(text: 'My contacts'),
                Tab(text: label('Incoming', incoming.length)),
                Tab(text: label('Sent', sent.length)),
              ],
            ),
            Expanded(
              child: AsyncView(
                value: ref.watch(contactsProvider),
                errorMessage: 'Your contacts could not be loaded.',
                onRetry: () => ref.invalidate(contactsProvider),
                builder: (_) => TabBarView(
                  children: [
                    const _MyContacts(),
                    RequestList(
                      title: 'Incoming requests',
                      requests: incoming,
                      emptyTitle: 'No pending requests',
                      emptyMessage:
                          'New friend requests will wait here for you.',
                    ),
                    RequestList(
                      title: 'Sent requests',
                      requests: sent,
                      emptyTitle: 'No sent requests',
                      emptyMessage: 'Requests you send stay here until they are answered.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyContacts extends ConsumerStatefulWidget {
  const _MyContacts();

  @override
  ConsumerState<_MyContacts> createState() => _MyContactsState();
}

class _MyContactsState extends ConsumerState<_MyContacts>
    with AutomaticKeepAliveClientMixin {
  String _query = '';

  /// Keeps what was typed while another tab is open.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final friends = ref.watch(friendsProvider);
    if (friends.isEmpty) {
      return EmptyState(
        title: 'No contacts yet',
        message: 'Find people you know and send them a friend request.',
        action: OutlinedButton(
          onPressed: () => context.push(AppRoutes.findPeople),
          child: const Text('Search ${AppConfig.appName}'),
        ),
      );
    }
    final List<ContactModel> matches = friends
        .where((c) => c.user.matches(_query))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(
            hint: 'Search your contacts',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: matches.isEmpty
              ? EmptyState(
                  title: 'No contact found',
                  message: 'None of your contacts matches "${_query.trim()}".',
                )
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: SectionHeader('Friends', count: matches.length),
                    ),
                    SliverUserGrid(people: matches),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                ),
        ),
      ],
    );
  }
}
