import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/validators.dart';
import '../data/profile_repository.dart';

/// Username input that asks the database whether a name is free while someone
/// types. It is a hint: the database decides again when the name is saved.
class UsernameField extends ConsumerStatefulWidget {
  const UsernameField({
    required this.controller,
    this.current = '',
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;

  /// The name already in use by this person, which needs no check.
  final String current;
  final bool autofocus;
  final VoidCallback? onChanged;
  final VoidCallback? onSubmitted;

  @override
  ConsumerState<UsernameField> createState() => _UsernameFieldState();
}

class _UsernameFieldState extends ConsumerState<UsernameField> {
  Timer? _debounce;
  late String _seen = widget.controller.text;
  bool _isChecking = false;
  UsernameStatus? _status;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _debounce?.cancel();
    super.dispose();
  }

  void _onText() {
    final name = widget.controller.text;
    if (name == _seen) return;
    _seen = name;
    _debounce?.cancel();
    widget.onChanged?.call();
    final worthChecking =
        name != widget.current && Validators.username(name) == null;
    setState(() {
      _status = null;
      _isChecking = worthChecking;
    });
    if (worthChecking) {
      _debounce = Timer(const Duration(milliseconds: 450), () => _check(name));
    }
  }

  Future<void> _check(String name) async {
    UsernameStatus? status;
    try {
      status = await ref.read(profileRepositoryProvider).checkUsername(name);
    } on AppException {
      // No hint while offline. Saving reports the real problem.
    }
    // Ignore an answer about a name that has since been edited.
    if (!mounted || widget.controller.text != name) return;
    setState(() {
      _status = status;
      _isChecking = false;
    });
  }

  String? get _refusal => switch (_status) {
    UsernameStatus.taken => AppErrorType.usernameTaken.message,
    UsernameStatus.reserved => AppErrorType.usernameReserved.message,
    UsernameStatus.invalid => AppErrorType.usernameInvalid.message,
    UsernameStatus.available || null => null,
  };

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    autofocus: widget.autofocus,
    autocorrect: false,
    enableSuggestions: false,
    validator: (value) => Validators.username(value) ?? _refusal,
    inputFormatters: [
      FilteringTextInputFormatter.deny(RegExp(r'\s')),
      LengthLimitingTextInputFormatter(30),
    ],
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
    forceErrorText: _refusal,
    decoration: InputDecoration(
      labelText: 'Username',
      prefixIcon: const Icon(Icons.alternate_email_rounded),
      helperText: _status == UsernameStatus.available
          ? 'This username is available'
          : 'Letters, numbers and underscores',
      helperStyle: context.text.bodySmall,
      suffixIcon: _isChecking
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            )
          : _status == UsernameStatus.available
          ? Icon(Icons.check_circle_rounded, color: context.palette.success)
          : null,
    ),
  );
}
