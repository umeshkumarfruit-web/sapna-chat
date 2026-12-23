import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Theme-aware colours that Material's [ColorScheme] has no slot for.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.textPrimary,
    required this.textSecondary,
    required this.accentText,
    required this.divider,
    required this.tint,
    required this.surface,
    required this.field,
    required this.chatBackground,
    required this.sentBubble,
    required this.receivedBubble,
    required this.success,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });

  final Color textPrimary;
  final Color textSecondary;

  /// Orange that stays readable at small text sizes.
  final Color accentText;
  final Color divider;

  /// Soft orange wash for selected rows, chips and icon tiles.
  final Color tint;
  final Color surface;
  final Color field;
  final Color chatBackground;
  final Color sentBubble;
  final Color receivedBubble;
  final Color success;
  final Color shimmerBase;
  final Color shimmerHighlight;

  static const AppPalette light = AppPalette(
    textPrimary: AppColors.textPrimary,
    textSecondary: Color(0xFF6F6F6F),
    accentText: AppColors.primaryText,
    divider: AppColors.divider,
    tint: AppColors.lightOrange,
    surface: AppColors.background,
    field: Color(0xFFF7F5F3),
    chatBackground: Color(0xFFFFF9F4),
    sentBubble: Color(0xFFFFDFC2),
    receivedBubble: AppColors.background,
    success: AppColors.success,
    shimmerBase: Color(0xFFF3EFEB),
    shimmerHighlight: Color(0xFFFCFAF8),
  );

  static const AppPalette dark = AppPalette(
    textPrimary: Color(0xFFF6F1EC),
    textSecondary: Color(0xFFABA29A),
    accentText: AppColors.secondary,
    divider: Color(0xFF322C27),
    tint: Color(0xFF3A2616),
    surface: Color(0xFF1F1B18),
    field: Color(0xFF2A2521),
    chatBackground: Color(0xFF14110F),
    sentBubble: Color(0xFF6B3608),
    receivedBubble: Color(0xFF2A2521),
    success: Color(0xFF3CCB86),
    shimmerBase: Color(0xFF26211D),
    shimmerHighlight: Color(0xFF352E29),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      accentText: mix(accentText, other.accentText),
      divider: mix(divider, other.divider),
      tint: mix(tint, other.tint),
      surface: mix(surface, other.surface),
      field: mix(field, other.field),
      chatBackground: mix(chatBackground, other.chatBackground),
      sentBubble: mix(sentBubble, other.sentBubble),
      receivedBubble: mix(receivedBubble, other.receivedBubble),
      success: mix(success, other.success),
      shimmerBase: mix(shimmerBase, other.shimmerBase),
      shimmerHighlight: mix(shimmerHighlight, other.shimmerHighlight),
    );
  }
}
