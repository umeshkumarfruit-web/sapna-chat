import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/message_model.dart';
import '../data/chat_media_repository.dart';

/// Opens the private file of a video, once.
mixin _VideoLoader<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  VideoPlayerController? player;
  bool hasFailed = false;

  Future<void> open(MessageMedia media, {required bool play}) async {
    setState(() => hasFailed = false);
    VideoPlayerController? opened;
    try {
      final link = await ref.read(chatMediaRepositoryProvider).link(media.path);
      if (!mounted) return;
      opened = VideoPlayerController.networkUrl(Uri.parse(link));
      await opened.initialize();
      if (!mounted) {
        await opened.dispose();
        return;
      }
      setState(() => player = opened);
      if (play) await opened.play();
    } on AppException {
      if (mounted) setState(() => hasFailed = true);
    } on Object {
      // Each platform reports an unplayable file in its own way.
      await opened?.dispose();
      if (mounted) setState(() => hasFailed = true);
    }
  }

  @override
  void dispose() {
    unawaited(player?.dispose());
    super.dispose();
  }
}

/// The first picture of a video, with its length.
class VideoThumbnail extends ConsumerStatefulWidget {
  const VideoThumbnail({required this.media, super.key});

  final MessageMedia media;

  @override
  ConsumerState<VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends ConsumerState<VideoThumbnail>
    with _VideoLoader {
  Timer? _start;

  @override
  void initState() {
    super.initState();
    // Videos that only fly past while scrolling are not opened.
    if (widget.media.bytes == null) {
      _start = Timer(
        const Duration(milliseconds: 400),
        () => open(widget.media, play: false),
      );
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = player;
    final length = widget.media.duration;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black87),
        if (video != null)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox.fromSize(
              size: video.value.size,
              child: VideoPlayer(video),
            ),
          ),
        const Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black54,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: EdgeInsets.all(10),
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 34,
              ),
            ),
          ),
        ),
        if (length != null)
          Positioned(
            left: 10,
            bottom: 8,
            child: Text(
              DateLabels.duration(length),
              style: context.text.labelSmall?.copyWith(
                color: Colors.white,
                shadows: const [Shadow(blurRadius: 4)],
              ),
            ),
          ),
      ],
    );
  }
}

/// A video with play, pause and a line to seek on.
class VideoView extends ConsumerStatefulWidget {
  const VideoView({required this.media, super.key});

  final MessageMedia media;

  @override
  ConsumerState<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends ConsumerState<VideoView> with _VideoLoader {
  @override
  void initState() {
    super.initState();
    unawaited(Future.microtask(() => open(widget.media, play: true)));
  }

  @override
  Widget build(BuildContext context) {
    final video = player;
    if (hasFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(
              'This video could not be played.',
              style: context.text.bodyMedium?.copyWith(color: Colors.white),
            ),
            FilledButton(
              onPressed: () => open(widget.media, play: true),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (video == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
          semanticsLabel: 'Loading video',
        ),
      );
    }
    return ValueListenableBuilder(
      valueListenable: video,
      builder: (context, value, _) {
        void toggle() =>
            unawaited(value.isPlaying ? video.pause() : video.play());
        return SafeArea(
          child: Column(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: toggle,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: value.aspectRatio,
                      child: VideoPlayer(video),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 20, 12),
                child: Row(
                  spacing: 8,
                  children: [
                    IconButton(
                      tooltip: value.isPlaying ? 'Pause' : 'Play',
                      color: Colors.white,
                      icon: Icon(
                        value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      onPressed: toggle,
                    ),
                    Expanded(
                      child: VideoProgressIndicator(
                        video,
                        allowScrubbing: true,
                        colors: VideoProgressColors(
                          playedColor: context.colors.primary,
                        ),
                      ),
                    ),
                    Text(
                      '${DateLabels.duration(value.position)} / '
                      '${DateLabels.duration(value.duration)}',
                      style: context.text.labelSmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
