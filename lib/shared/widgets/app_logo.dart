import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../core/constants/app_assets.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/theme/app_typography.dart';

/// The bubble mark, with the wordmark when [showName] is true.
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 34, this.showName = true, super.key});

  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final mark = SvgPicture.asset(
      AppAssets.logoMark,
      width: size,
      height: size,
      excludeFromSemantics: showName,
      semanticsLabel: showName ? null : AppConfig.appName,
    );
    if (!showName) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: size * 0.24,
      children: [
        mark,
        Flexible(
          // Baloo 2 sits high in its line box. This centres it on the mark.
          child: Padding(
            padding: EdgeInsets.only(top: size * 0.12),
            child: Text(
              AppConfig.appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.wordmark(
                color: context.palette.textPrimary,
                size: size * 0.7,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
