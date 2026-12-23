import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/contact_model.dart';
import '../../../shared/widgets/fade_slide_in.dart';
import 'user_card.dart';

/// Cards in one column on phones, more when there is room. Only the cards on
/// screen exist, and only those follow anyone's presence.
class SliverUserGrid extends StatelessWidget {
  const SliverUserGrid({required this.people, this.onNearEnd, super.key});

  final List<ContactModel> people;

  /// Called after a frame that built one of the last cards. Can come often.
  final VoidCallback? onNearEnd;

  @override
  Widget build(BuildContext context) => SliverPadding(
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
      itemCount: people.length,
      itemBuilder: (_, i) {
        if (onNearEnd case final callback? when i >= people.length - 3) {
          WidgetsBinding.instance.addPostFrameCallback((_) => callback());
        }
        return FadeSlideIn(
          key: ValueKey(people[i].user.id),
          child: UserCard(contact: people[i]),
        );
      },
    ),
  );
}
