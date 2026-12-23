import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/message_model.dart';
import '../data/chat_media_repository.dart';

/// A photo from a message: the picked bytes while it is on its way, then the
/// private file. The cache knows it by its path, because links change.
class ChatPhoto extends ConsumerWidget {
  const ChatPhoto({
    required this.media,
    this.fit = BoxFit.cover,
    this.label = 'Photo',
    super.key,
  });

  final MessageMedia media;
  final BoxFit fit;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = media.bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        semanticLabel: label,
        errorBuilder: (_, _, _) => const _Unavailable(),
      );
    }
    void retry() => ref.invalidate(mediaLinkProvider(media.path));
    return switch (ref.watch(mediaLinkProvider(media.path))) {
      AsyncValue(:final String value) => Semantics(
        image: true,
        label: label,
        child: CachedNetworkImage(
          imageUrl: value,
          cacheKey: media.path,
          fit: fit,
          placeholder: (_, _) => const _Loading(),
          errorWidget: (_, _, _) => _Unavailable(onRetry: retry),
        ),
      ),
      AsyncError() => _Unavailable(onRetry: retry),
      _ => const _Loading(),
    };
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.palette.shimmerBase);
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.palette.tint,
    child: Center(
      child: onRetry == null
          ? Icon(Icons.image_outlined, color: context.palette.accentText)
          : IconButton(
              tooltip: 'Load again',
              color: context.palette.accentText,
              icon: const Icon(Icons.refresh_rounded),
              onPressed: onRetry,
            ),
    ),
  );
}
