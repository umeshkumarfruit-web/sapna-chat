import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/form_message.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_input.dart';
import '../widgets/submit_state.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with SubmitState {
  final _code = TextEditingController();
  Timer? _timer;
  bool _isResending = false;
  bool _isIncomplete = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  /// Counted from the send time, so it stays right after the app was paused.
  int _secondsLeft(CodeRequest? request) {
    if (request == null) return 0;
    final passed = DateTime.now().difference(request.sentAt).inSeconds;
    return (AppConfig.otpResendSeconds - passed).clamp(
      0,
      AppConfig.otpResendSeconds,
    );
  }

  Future<void> _verify() async {
    if (_code.text.length < AppConfig.otpLength) {
      setState(() => _isIncomplete = true);
      return;
    }
    final verified = await submit(() async {
      await ref.read(codeRequestProvider.notifier).verify(_code.text);
      try {
        // Keep the button busy until the router knows where to go.
        await ref.read(profileProvider.future);
      } on AppException {
        // Signed in. The router shows the Try again page for the profile.
      }
    });
    if (verified || !mounted) return;
    _code.clear();
  }

  Future<void> _resend() async {
    if (_isResending || isSubmitting) return;
    _code.clear();
    setState(() {
      _isResending = true;
      _isIncomplete = false;
    });
    final sent = await submit(
      () => ref.read(codeRequestProvider.notifier).resend(),
    );
    if (!mounted) return;
    setState(() => _isResending = false);
    if (sent) AppFeedback.show(context, 'A new code is on its way.');
  }

  void _onChanged(String _) {
    clearError();
    if (_isIncomplete) setState(() => _isIncomplete = false);
  }

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(codeRequestProvider);
    final wait = _secondsLeft(request);
    final error = _isIncomplete
        ? 'Enter all ${AppConfig.otpLength} digits'
        : submitError?.message;
    return AuthScaffold(
      canGoBack: true,
      title: 'Enter the code',
      message:
          'We sent a ${AppConfig.otpLength}-digit code to '
          '${request?.phone ?? 'your number'}.',
      children: [
        OtpInput(
          controller: _code,
          length: AppConfig.otpLength,
          hasError: error != null,
          onChanged: _onChanged,
          onCompleted: _verify,
        ),
        FormMessage(error),
        const SizedBox(height: AppSpace.xl),
        AppButton(
          label: 'Continue',
          isLoading: isSubmitting,
          onPressed: _verify,
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: wait > 0 || isSubmitting ? null : _resend,
            child: Text(wait > 0 ? 'Resend code in ${wait}s' : 'Resend code'),
          ),
        ),
      ],
    );
  }
}
