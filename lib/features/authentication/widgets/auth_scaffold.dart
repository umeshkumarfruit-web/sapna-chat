import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/app_logo.dart';

/// Shared frame of every sign-in step. Wide screens add a brand panel.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    required this.title,
    required this.message,
    required this.children,
    this.showLogo = false,
    this.canGoBack = false,
    super.key,
  });

  final String title;
  final String message;
  final List<Widget> children;
  final bool showLogo;

  /// Shows Back even when the step was opened directly.
  final bool canGoBack;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final form = SafeArea(
      child: Align(
        // Later steps start at the top on phones, clear of the keyboard.
        alignment: showLogo || !context.isCompact
            ? Alignment.center
            : Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLogo && context.isCompact) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: AppLogo(size: 64, showName: false),
                  ),
                  const SizedBox(height: 18),
                ],
                Semantics(
                  header: true,
                  child: Text(title, style: context.text.headlineMedium),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: context.text.bodyLarge?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
    final page = Scaffold(
      appBar: canPop || canGoBack
          ? AppBar(leading: const AppBackButton(fallback: AppRoutes.login))
          : null,
      body: form,
    );
    if (context.isCompact) return page;
    return Material(
      child: Row(
        children: [
          const Expanded(child: _BrandPanel()),
          Expanded(child: page),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: AppColors.brandGradient),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            SvgPicture.asset(
              AppAssets.logoMarkWhite,
              width: 150,
              excludeFromSemantics: true,
            ),
            Text(
              AppConfig.appName,
              style: AppTypography.wordmark(color: Colors.white, size: 50),
            ),
            Text(
              AppConfig.tagline,
              textAlign: TextAlign.center,
              style: context.text.titleLarge?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}
