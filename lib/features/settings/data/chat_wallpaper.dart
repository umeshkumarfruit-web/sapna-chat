import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';

enum ChatWallpaper {
  stars('Dream stars', null, null, hasPattern: true),
  plain('Plain', null, null),
  sand('Sand', Color(0xFFF4E8D8), Color(0xFF2A2219)),
  sage('Sage', Color(0xFFE4EDE3), Color(0xFF1A231C)),
  rose('Rose', Color(0xFFF8E4DF), Color(0xFF2B1C1A)),
  clay('Clay', Color(0xFFEBD3C2), Color(0xFF301F16));

  const ChatWallpaper(
    this.label,
    this._light,
    this._dark, {
    this.hasPattern = false,
  });

  final String label;
  final Color? _light;
  final Color? _dark;
  final bool hasPattern;

  Color color(BuildContext context) =>
      (context.theme.brightness == Brightness.dark ? _dark : _light) ??
      context.palette.chatBackground;
}
