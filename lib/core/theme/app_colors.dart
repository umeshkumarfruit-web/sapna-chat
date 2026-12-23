import 'package:material_ui/material_ui.dart';

/// Sapna Chat brand colours. Widgets should read theme-aware colours from
/// `context.palette` or the colour scheme, and use these only for brand marks.
abstract final class AppColors {
  static const Color primary = Color(0xFFFF7900);
  static const Color secondary = Color(0xFFFF9A3D);
  static const Color lightOrange = Color(0xFFFFF0E4);
  static const Color background = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF292929);
  static const Color textSecondary = Color(0xFF777777);
  static const Color divider = Color(0xFFEEEEEE);
  static const Color success = Color(0xFF20B26B);
  static const Color error = Color(0xFFE54848);

  /// Primary darkened until small text on white passes WCAG AA (4.6:1).
  static const Color primaryText = Color(0xFFBF5600);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [secondary, primary],
  );

  /// Backgrounds offered by the text story editor.
  static const List<List<Color>> storyGradients = [
    [Color(0xFFFF9A3D), Color(0xFFFF7900)],
    [Color(0xFFE5574F), Color(0xFF9C2F2A)],
    [Color(0xFF2FA37A), Color(0xFF17604A)],
    [Color(0xFFF2B33D), Color(0xFFD9682B)],
    [Color(0xFF5A3524), Color(0xFF2A1712)],
  ];
}
