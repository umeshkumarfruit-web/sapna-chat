import 'package:material_ui/material_ui.dart';

/// Warm dusk gradient behind every call design.
class CallBackdrop extends StatelessWidget {
  const CallBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9A4508), Color(0xFF4A2410), Color(0xFF1B1310)],
        stops: [0, 0.5, 1],
      ),
    ),
    child: SafeArea(child: SizedBox.expand(child: child)),
  );
}
