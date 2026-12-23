import 'package:material_ui/material_ui.dart';

import '../../../models/contact_model.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../contacts/widgets/user_grid.dart';

/// Open requests in one direction, or an empty state.
class RequestList extends StatelessWidget {
  const RequestList({
    required this.title,
    required this.requests,
    required this.emptyTitle,
    required this.emptyMessage,
    super.key,
  });

  final String title;
  final List<ContactModel> requests;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => requests.isEmpty
      ? EmptyState(title: emptyTitle, message: emptyMessage)
      : CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SectionHeader(title, count: requests.length),
            ),
            SliverUserGrid(people: requests),
            // Keeps the last card clear of the button.
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        );
}
