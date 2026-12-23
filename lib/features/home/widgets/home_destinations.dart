import 'package:material_ui/material_ui.dart';

typedef HomeDestination = ({IconData icon, IconData selected, String label});

const List<HomeDestination> homeDestinations = [
  (
    icon: Icons.chat_bubble_outline_rounded,
    selected: Icons.chat_bubble_rounded,
    label: 'Chats',
  ),
  (
    icon: Icons.auto_awesome_outlined,
    selected: Icons.auto_awesome_rounded,
    label: 'Updates',
  ),
  (icon: Icons.call_outlined, selected: Icons.call_rounded, label: 'Calls'),
  (
    icon: Icons.people_outline_rounded,
    selected: Icons.people_rounded,
    label: 'Contacts',
  ),
];
