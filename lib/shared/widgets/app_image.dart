import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

/// Shows picked bytes, a bundled SVG or raster asset, or a cached https image.
class AppImage extends StatelessWidget {
  const AppImage({
    this.source,
    this.bytes,
    this.fit = BoxFit.cover,
    this.label,
    this.cacheKey,
    super.key,
  });

  final String? source;
  final Uint8List? bytes;
  final BoxFit fit;
  final String? label;

  /// Names the picture when its link changes from time to time.
  final String? cacheKey;

  @override
  Widget build(BuildContext context) {
    final data = bytes;
    if (data != null) {
      return Image.memory(
        data,
        fit: fit,
        gaplessPlayback: true,
        semanticLabel: label,
        errorBuilder: (_, _, _) => const _Fallback(),
      );
    }
    final path = source;
    if (path == null || path.isEmpty) return const _Fallback();
    if (path.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: path,
        cacheKey: cacheKey,
        fit: fit,
        placeholder: (_, _) => ColoredBox(color: context.palette.shimmerBase),
        errorWidget: (_, _, _) => const _Fallback(),
      );
    }
    if (path.endsWith('.svg')) {
      return SvgPicture.asset(
        path,
        fit: fit,
        semanticsLabel: label,
        excludeFromSemantics: label == null,
      );
    }
    return Image.asset(path, fit: fit, semanticLabel: label);
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.palette.tint,
    child: Center(
      child: Icon(Icons.image_outlined, color: context.palette.accentText),
    ),
  );
}
