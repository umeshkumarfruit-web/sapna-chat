import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/helpers/date_labels.dart';
import '../../../../shared/widgets/dream_dots.dart';

/// Recording UI preview. It counts seconds but never opens the microphone.
class RecordingBar extends StatefulWidget {
  const RecordingBar({required this.onFinished, super.key});

  /// Receives the length, or null when the preview was discarded.
  final ValueChanged<Duration?> onFinished;

  @override
  State<RecordingBar> createState() => _RecordingBarState();
}

class _RecordingBarState extends State<RecordingBar> {
  int _seconds = 0;
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() => _seconds++),
  );

  @override
  void initState() {
    super.initState();
    _timer.isActive;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
    child: Row(
      spacing: 8,
      children: [
        IconButton(
          tooltip: 'Discard',
          color: context.colors.error,
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => widget.onFinished(null),
        ),
        Text(
          DateLabels.duration(Duration(seconds: _seconds)),
          style: context.text.titleMedium,
        ),
        const DreamDots(size: 7),
        Expanded(
          child: Text(
            'Preview, not recording',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall,
          ),
        ),
        IconButton.filled(
          tooltip: 'Add voice note preview',
          icon: const Icon(Icons.send_rounded),
          style: IconButton.styleFrom(fixedSize: const Size.square(48)),
          onPressed: () =>
              widget.onFinished(Duration(seconds: _seconds.clamp(1, 3600))),
        ),
      ],
    ),
  );
}
