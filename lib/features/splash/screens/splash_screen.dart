import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/router_gate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/dream_dots.dart';

/// White splash: the bubble pops in, the name rises, the loader starts.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const Duration hold = Duration(milliseconds: 2400);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..forward();
  Timer? _timer;

  late final Animation<double> _pop = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.6, curve: Curves.easeOutBack),
  );
  late final Animation<double> _name = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.4, 0.85, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _loader = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.75, 1),
  );

  @override
  void initState() {
    super.initState();
    _timer = Timer(SplashScreen.hold, () {
      // The router then sends each person to the right screen.
      if (mounted) ref.read(splashFinishedProvider.notifier).finish();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: CurvedAnimation(
              parent: _controller,
              curve: const Interval(0, 0.25),
            ),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.6, end: 1).animate(_pop),
              child: const AppLogo(size: 128, showName: false),
            ),
          ),
          const SizedBox(height: 18),
          FadeTransition(
            opacity: _name,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.35),
                end: Offset.zero,
              ).animate(_name),
              child: Column(
                children: [
                  Text(
                    AppConfig.appName,
                    style: AppTypography.wordmark(
                      color: AppColors.textPrimary,
                      size: 40,
                    ),
                  ),
                  Text(
                    AppConfig.tagline,
                    style: context.text.bodyMedium?.copyWith(
                      color: const Color(0xFF6F6F6F),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 44),
          FadeTransition(opacity: _loader, child: const DreamDots(size: 11)),
        ],
      ),
    ),
  );
}
