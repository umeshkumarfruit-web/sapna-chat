import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/app_image.dart';
import '../controllers/stories_controller.dart';

/// Previews the chosen photo and takes a caption before sharing.
class PhotoStoryScreen extends ConsumerStatefulWidget {
  const PhotoStoryScreen({required this.bytes, super.key});

  final Uint8List bytes;

  @override
  ConsumerState<PhotoStoryScreen> createState() => _PhotoStoryScreenState();
}

class _PhotoStoryScreenState extends ConsumerState<PhotoStoryScreen> {
  final _caption = TextEditingController();

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  void _share() {
    ref
        .read(storiesProvider.notifier)
        .addPhoto(widget.bytes, _caption.text.trim());
    context.go(AppRoutes.updates);
    AppFeedback.show(context, 'Added to your story on this device.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      titleTextStyle: context.text.titleLarge?.copyWith(color: Colors.white),
      title: const Text('Preview'),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: AppImage(
              bytes: widget.bytes,
              fit: BoxFit.contain,
              label: 'Your photo',
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _caption,
                      maxLength: 120,
                      textCapitalization: TextCapitalization.sentences,
                      style: context.text.bodyMedium?.copyWith(
                        color: Colors.white,
                      ),
                      cursorColor: Colors.white,
                      decoration: InputDecoration(
                        counterText: '',
                        fillColor: Colors.white12,
                        hintText: 'Add a caption',
                        hintStyle: context.text.bodyMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                  FilledButton(onPressed: _share, child: const Text('Share')),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
