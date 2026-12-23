import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import '../../core/extensions/context_extensions.dart';

class SearchField extends StatefulWidget {
  const SearchField({
    required this.hint,
    required this.onChanged,
    this.focusNode,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    focusNode: widget.focusNode,
    onChanged: widget.onChanged,
    textInputAction: TextInputAction.search,
    style: context.text.bodyMedium,
    decoration: InputDecoration(
      hintText: widget.hint,
      hintStyle: context.text.bodyMedium?.copyWith(
        color: context.palette.textSecondary,
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
      prefixIcon: const Icon(Icons.search_rounded, size: 22),
      suffixIcon: ListenableBuilder(
        listenable: _controller,
        builder: (_, _) => _controller.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: _clear,
              ),
      ),
      border: _border(Colors.transparent),
      enabledBorder: _border(Colors.transparent),
      focusedBorder: _border(context.colors.primary),
    ),
  );

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: color, width: 1.6),
  );
}
