import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Figtree for the interface, Baloo 2 (Latin + Devanagari) for the wordmark.
abstract final class AppTypography {
  /// Loads every bundled weight before the first frame, so text never shifts.
  /// Nothing is downloaded: the files are in assets/fonts.
  static Future<void> load() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    textTheme(Colors.black, Colors.black);
    wordmark(color: Colors.black);
    try {
      await GoogleFonts.pendingFonts();
    } on Object catch (error) {
      // A missing font must not stop the app; the system font is used instead.
      debugPrint('Bundled font could not be loaded: $error');
    }
  }

  static TextStyle wordmark({required Color color, double size = 24}) =>
      GoogleFonts.baloo2(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.1,
        letterSpacing: -0.2,
      );

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle style(
      double size,
      FontWeight weight, {
      double height = 1.35,
      double spacing = 0,
      Color? color,
    }) => GoogleFonts.figtree(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: color ?? primary,
    );

    return TextTheme(
      displaySmall: style(34, FontWeight.w800, height: 1.12, spacing: -0.8),
      headlineMedium: style(28, FontWeight.w800, height: 1.18, spacing: -0.6),
      headlineSmall: style(23, FontWeight.w700, height: 1.22, spacing: -0.4),
      titleLarge: style(20, FontWeight.w700, height: 1.25, spacing: -0.2),
      titleMedium: style(16, FontWeight.w600),
      titleSmall: style(14, FontWeight.w600),
      bodyLarge: style(16, FontWeight.w400, height: 1.45),
      bodyMedium: style(15, FontWeight.w400, height: 1.42),
      bodySmall: style(13, FontWeight.w400, color: secondary),
      labelLarge: style(16, FontWeight.w700),
      labelMedium: style(13, FontWeight.w600),
      labelSmall: style(11.5, FontWeight.w500, color: secondary),
    );
  }
}
