import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exceptions.dart';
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

  /// The same for every try.
  final String _id = const Uuid().v4();
  bool _isSharing = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() => _isSharing = true);
    try {
      await ref
          .read(storiesProvider.notifier)
          .share(_id, text: _caption.text.trim(), photo: widget.bytes);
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
                  FilledButton(
                    onPressed: _isSharing ? null : _share,
                    child: Text(_isSharing ? 'Sharing…' : 'Share'),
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
