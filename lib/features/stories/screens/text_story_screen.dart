import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../controllers/stories_controller.dart';

class TextStoryScreen extends ConsumerStatefulWidget {
  const TextStoryScreen({super.key});

  @override
  ConsumerState<TextStoryScreen> createState() => _TextStoryScreenState();
}

class _TextStoryScreenState extends ConsumerState<TextStoryScreen> {
  final _text = TextEditingController();
  int _gradient = 0;

  /// The same for every try.
  final String _id = const Uuid().v4();
  bool _isSharing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() => _isSharing = true);
    try {
      await ref
          .read(storiesProvider.notifier)
          .share(_id, text: _text.text.trim(), gradient: _gradient);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _isSharing = false);
      AppFeedback.show(context, error.message);
      return;
    }
    if (!mounted) return;
    context.go(AppRoutes.updates);
    AppFeedback.show(context, 'Shared with your friends for 24 hours.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AnimatedContainer(
      duration: AppMotion.medium,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.storyGradients[_gradient],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    color: Colors.white,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go(AppRoutes.updates),
                  ),
                  const Spacer(),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (_, value, _) => FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryText,
                        disabledBackgroundColor: Colors.white38,
                        disabledForegroundColor: Colors.white,
                      ),
                      onPressed: _isSharing || value.text.trim().isEmpty
                          ? null
                          : _share,
                      icon: const Icon(Icons.send_rounded, size: 19),
                      label: Text(_isSharing ? 'Sharing…' : 'Share'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: TextField(
                      controller: _text,
                      autofocus: true,
                      maxLines: null,
                      maxLength: 160,
                      textAlign: TextAlign.center,
                      cursorColor: Colors.white,
                      textCapitalization: TextCapitalization.sentences,
                      style: context.text.displaySmall?.copyWith(
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Write something',
                        hintStyle: context.text.displaySmall?.copyWith(
                          color: Colors.white70,
                        ),
                        counterStyle: context.text.labelSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Wrap(
                spacing: 12,
                children: [
                  for (final (i, colors) in AppColors.storyGradients.indexed)
                    _Swatch(
                      colors: colors,
                      index: i,
                      isSelected: i == _gradient,
                      onTap: () => setState(() => _gradient = i),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.colors,
    required this.index,
    required this.isSelected,
    required this.onTap,
  });

  final List<Color> colors;
  final int index;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: isSelected,
    label: 'Background ${index + 1}',
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: colors),
          border: Border.all(
            color: Colors.white.withValues(alpha: isSelected ? 1 : 0.5),
            width: isSelected ? 3.5 : 1.5,
          ),
        ),
      ),
    ),
  );
}
