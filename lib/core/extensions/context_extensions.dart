import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';
import '../utils/breakpoints.dart';

extension AppContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get text => theme.textTheme;
  ColorScheme get colors => theme.colorScheme;
  AppPalette get palette => theme.extension<AppPalette>() ?? AppPalette.light;

  /// Phones: bottom navigation and full-screen conversations.
  bool get isCompact => MediaQuery.sizeOf(this).width < Breakpoints.twoPane;

  /// Desktops: the sidebar shows labels.
  bool get isExpanded =>
      MediaQuery.sizeOf(this).width >= Breakpoints.extendedSidebar;

  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}
