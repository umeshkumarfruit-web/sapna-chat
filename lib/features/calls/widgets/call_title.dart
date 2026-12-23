import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';

class CallTitle extends StatelessWidget {
  const CallTitle({required this.name, required this.status, super.key});

  final String name;
  final String status;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      spacing: 6,
      children: [
        Text(
          name,
          textAlign: TextAlign.center,
          style: context.text.displaySmall?.copyWith(color: Colors.white),
        ),
        Text(
          status,
          textAlign: TextAlign.center,
          style: context.text.bodyLarge?.copyWith(color: Colors.white),
        ),
      ],
    ),
  );
}
