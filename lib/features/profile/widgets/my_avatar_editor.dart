import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/avatar_editor.dart';
import '../providers/profile_provider.dart';

/// My profile picture. Changes are uploaded at once.
class MyAvatarEditor extends ConsumerStatefulWidget {
  const MyAvatarEditor({this.size = 116, super.key});

  final double size;

  @override
  ConsumerState<MyAvatarEditor> createState() => _MyAvatarEditorState();
}

class _MyAvatarEditorState extends ConsumerState<MyAvatarEditor> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _isBusy = true);
    var message = done;
    try {
      await action();
    } on AppException catch (error) {
      message = error.message;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    AppFeedback.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final profile = ref.read(profileProvider.notifier);
    return AvatarEditor(
      size: widget.size,
      image: user.avatar,
      isBusy: _isBusy,
      onPicked: (bytes) =>
          _run(() => profile.replacePhoto(bytes), 'Profile picture updated.'),
      onRemoved: user.avatarPath == null
          ? null
          : () => _run(profile.removePhoto, 'Profile picture removed.'),
    );
  }
}
