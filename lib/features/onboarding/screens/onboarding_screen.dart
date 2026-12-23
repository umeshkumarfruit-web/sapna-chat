import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_logo.dart';
import '../widgets/onboarding_page.dart';
import '../widgets/page_dots.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<OnboardingContent> _pages = [
    OnboardingContent(
      image: AppAssets.onboardingConnect,
      title: 'Connect with people',
      message:
          'Find friends and family, start a chat, and keep every '
          'conversation in one warm place.',
    ),
    OnboardingContent(
      image: AppAssets.onboardingStories,
      title: 'Share moments through stories',
      message:
          'Post a photo or a thought. It stays up for a day, then '
          'makes room for the next one.',
    ),
    OnboardingContent(
      image: AppAssets.onboardingCalls,
      title: 'Enjoy voice and video calls',
      message: 'Hear a voice or see a face with one tap from any chat.',
    ),
  ];

  final _controller = PageController();
  int _index = 0;

  bool get _isLast => _index == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() => context.go(AppRoutes.login);

  void _next() => _isLast
      ? _finish()
      : _controller.nextPage(
          duration: AppMotion.slow,
          curve: Curves.easeInOutCubic,
        );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 10, 0),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  const Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AppLogo(size: 32),
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: _isLast ? 0 : 1,
                    duration: AppMotion.fast,
                    child: TextButton(
                      onPressed: _isLast ? null : _finish,
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => OnboardingPage(
                content: _pages[i],
                index: i,
                controller: _controller,
              ),
            ),
          ),
          PageDots(count: _pages.length, index: _index),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AppButton(
                label: _isLast ? 'Get Started' : 'Next',
                onPressed: _next,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
