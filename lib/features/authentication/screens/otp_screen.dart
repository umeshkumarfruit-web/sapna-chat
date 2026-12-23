import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/preview_note.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_input.dart';
import '../widgets/submit_state.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({required this.phone, super.key});

  final String phone;

  /// Typing this shows how a rejected code will look.
  static const String sampleWrongCode = '000000';

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> with SubmitState {
  final _code = TextEditingController();
  Timer? _timer;
  int _wait = AppConfig.otpResendSeconds;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _wait = AppConfig.otpResendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_wait <= 1) timer.cancel();
      setState(() => _wait--);
    });
  }

  void _resend() {
    _code.clear();
    setState(() {
      _error = null;
      _startTimer();
    });
    AppFeedback.show(context, 'Preview only. No new code was sent.');
  }

  void _verify() {
    if (_code.text.length < AppConfig.otpLength) {
      setState(() => _error = 'Enter all ${AppConfig.otpLength} digits');
      return;
    }
    submit(() {
      if (_code.text == OtpScreen.sampleWrongCode) {
        setState(
          () => _error = 'That code is not right. Check it and try again',
        );
      } else {
        context.go(AppRoutes.profileSetup);
      }
    });
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    canGoBack: true,
    title: 'Enter the code',
    message: widget.phone.isEmpty
        ? 'Type the 6-digit code for your number.'
        : 'Type the 6-digit code for ${widget.phone}.',
    children: [
      OtpInput(
        controller: _code,
        length: AppConfig.otpLength,
        hasError: _error != null,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onCompleted: _verify,
      ),
      AnimatedSize(
        duration: AppMotion.fast,
        alignment: Alignment.topCenter,
        child: _error == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                ),
              ),
      ),
      const SizedBox(height: AppSpace.lg),
      const PreviewNote(
        'Preview: no SMS was sent and nothing is verified. Any 6 digits '
        'continue. Type ${OtpScreen.sampleWrongCode} to see the error state.',
      ),
      const SizedBox(height: AppSpace.xl),
      AppButton(label: 'Continue', isLoading: isSubmitting, onPressed: _verify),
      const SizedBox(height: 6),
      Center(
        child: TextButton(
          onPressed: _wait > 0 ? null : _resend,
          child: Text(_wait > 0 ? 'Resend code in ${_wait}s' : 'Resend code'),
        ),
      ),
    ],
  );
}
