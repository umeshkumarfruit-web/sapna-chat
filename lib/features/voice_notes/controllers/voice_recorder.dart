import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../models/message_model.dart';
import '../../media_sharing/data/media_reader.dart';

final voiceRecorderProvider = Provider.autoDispose<VoiceRecorder>((ref) {
  final recorder = VoiceRecorder(ref.watch(mediaReaderProvider));
  ref.onDispose(recorder.dispose);
  return recorder;
});

/// Records one voice note at a time.
class VoiceRecorder {
  VoiceRecorder(this._reader);

  static const Duration limit = Duration(minutes: 10);
  static const int _bars = 40;

  final MediaReader _reader;
  final AudioRecorder _recorder = AudioRecorder();
  final Stopwatch _clock = Stopwatch();
  final List<int> _levels = [];
  StreamSubscription<Amplitude>? _amplitude;

  Duration get elapsed => _clock.elapsed;

  /// False when the microphone is not allowed.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    // Phones play MP4 audio everywhere. Some browsers record only WebM.
    var encoder = AudioEncoder.wav;
    for (final choice in const [AudioEncoder.aacLc, AudioEncoder.opus]) {
      if (await _recorder.isEncoderSupported(choice)) {
        encoder = choice;
        break;
      }
    }
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/'
              'voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
    await _recorder.start(
      RecordConfig(encoder: encoder, bitRate: 48000, numChannels: 1),
      path: path,
    );
    _levels.clear();
    _clock
      ..reset()
      ..start();
    _amplitude = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 150))
        .listen((level) {
          // Speech is roughly between -45 and 0 decibels.
          final loudness = (level.current + 45) / 45 * 100;
          _levels.add(loudness.isFinite ? loudness.round().clamp(4, 100) : 4);
        });
    return true;
  }

  /// The finished note. Throws when nothing usable was recorded.
  Future<MessageMedia?> stop() async {
    _clock.stop();
    await _amplitude?.cancel();
    final path = await _recorder.stop();
    if (path == null) return null;
    final media = await _reader.readBytes(
      MessageType.voice,
      await XFile(path).readAsBytes(),
      fileName: 'Voice message',
    );
    return MessageMedia(
      path: '',
      mimeType: media.mimeType,
      sizeBytes: media.sizeBytes,
      fileName: media.fileName,
      duration: _clock.elapsed,
      waveform: _shrink(_levels),
      bytes: media.bytes,
    );
  }

  Future<void> cancel() async {
    _clock.stop();
    await _amplitude?.cancel();
    await _recorder.cancel();
  }

  /// The loudest value of each part, so that short peaks stay visible.
  static List<int> _shrink(List<int> levels) {
    if (levels.length <= _bars) return [...levels];
    final step = levels.length / _bars;
    return [
      for (var i = 0; i < _bars; i++)
        levels
            .sublist((i * step).floor(), ((i + 1) * step).floor())
            .reduce(math.max),
    ];
  }

  Future<void> dispose() async {
    await _amplitude?.cancel();
    await _recorder.dispose();
  }
}
