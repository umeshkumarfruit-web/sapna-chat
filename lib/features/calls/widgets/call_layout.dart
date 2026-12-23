import 'package:material_ui/material_ui.dart';

/// Centres [body] above [controls], and scrolls on very short screens.
class CallLayout extends StatelessWidget {
  const CallLayout({required this.body, required this.controls, super.key});

  final List<Widget> body;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: box.maxHeight,
          minWidth: box.maxWidth,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 24),
            Column(mainAxisSize: MainAxisSize.min, children: body),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 34),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: controls,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
