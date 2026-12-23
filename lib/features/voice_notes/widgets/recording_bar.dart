import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../controllers/voice_recorder.dart';

/// Records from the moment it appears until Send or Discard.
class RecordingBar extends ConsumerStatefulWidget {
  const RecordingBar({required this.onFinished, super.key});

  /// Receives the note, or null when there is none to send.
  final ValueChanged<MessageMedia?> onFinished;

  @override
  ConsumerState<RecordingBar> createState() => _RecordingBarState();
}

class _RecordingBarState extends ConsumerState<RecordingBar> {
  late final VoiceRecorder _recorder = ref.read(voiceRecorderProvider);
  Timer? _timer;
  bool _isRecording = false;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.start()) {
        _close('Allow microphone access to record a voice message.');
        return;
      }
    } on Object catch (error) {
      debugPrint('Recording not started: ${error.runtimeType}');
      _close('No microphone is available here.');
      return;
    }
    if (!mounted) {
      await _recorder.cancel();
      return;
    }
    setState(() => _isRecording = true);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_recorder.elapsed >= VoiceRecorder.limit) {
        unawaited(_send());
      } else {
        setState(() {});
      }
    });
  }

  void _close(String? message) {
    if (!mounted) return;
    if (message != null) AppFeedback.show(context, message);
    widget.onFinished(null);
  }

  Future<void> _send() async {
    if (!_isRecording || _isFinishing) return;
    _timer?.cancel();
    setState(() => _isFinishing = true);
    try {
      final note = await _recorder.stop();
      _isRecording = false;
      if (!mounted) return;
      if ((note?.duration ?? Duration.zero) < const Duration(seconds: 1)) {
        _close('Hold on a little longer to record a voice message.');
      } else {
        widget.onFinished(note);
      }
    } on AppException catch (error) {
      _close(error.message);
    }
  }

  void _discard() {
    _timer?.cancel();
    if (_isRecording) unawaited(_recorder.cancel());
    _isRecording = false;
    widget.onFinished(null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isRecording && !_isFinishing) unawaited(_recorder.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the recorder alive for as long as the bar is there.
    ref.watch(voiceRecorderProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
      child: Row(
        spacing: 8,
        children: [
          IconButton(
            tooltip: 'Discard',
            color: context.colors.error,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _isFinishing ? null : _discard,
          ),
          Text(
            DateLabels.duration(_recorder.elapsed),
            style: context.text.titleMedium,
          ),
          const DreamDots(size: 7),
          Expanded(
            child: Text(
              _isRecording ? 'Recording' : 'Starting the microphone',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall,
            ),
          ),
          IconButton.filled(
            tooltip: 'Send voice message',
            icon: const Icon(Icons.send_rounded),
            style: IconButton.styleFrom(fixedSize: const Size.square(48)),
            onPressed: _isRecording && !_isFinishing ? _send : null,
          ),
        ],
      ),
    );
  }
}
