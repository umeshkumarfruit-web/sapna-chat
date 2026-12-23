import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';

/// One real text field behind [length] drawn boxes, so paste, autofill and
/// screen readers all work.
class OtpInput extends StatefulWidget {
  const OtpInput({
    required this.controller,
    required this.length,
    required this.hasError,
    required this.onChanged,
    required this.onCompleted,
    super.key,
  });

  final TextEditingController controller;
  final int length;
  final bool hasError;
  final ValueChanged<String> onChanged;
  final VoidCallback onCompleted;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();

  @override
  void didUpdateWidget(OtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ready for the next try without another tap.
    if (widget.hasError && !oldWidget.hasError) _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    widget.onChanged(value);
    if (value.length == widget.length) widget.onCompleted();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Stack(
      children: [
        ExcludeSemantics(
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.controller, _focus]),
            builder: (context, _) {
              final text = widget.controller.text;
              return Row(
                spacing: 9,
                children: [
                  for (var i = 0; i < widget.length; i++)
                    Expanded(
                      child: _Box(
                        digit: i < text.length ? text[i] : '',
                        isActive:
                            _focus.hasFocus &&
                            i == text.length.clamp(0, widget.length - 1),
                        hasError: widget.hasError,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: true,
              showCursor: false,
              enableInteractiveSelection: false,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              decoration: const InputDecoration(labelText: 'One-time code'),
              onChanged: _changed,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Box extends StatelessWidget {
  const _Box({
    required this.digit,
    required this.isActive,
    required this.hasError,
  });

  final String digit;
  final bool isActive;
  final bool hasError;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.fast,
    height: 60,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: digit.isEmpty ? context.palette.field : context.palette.tint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        width: 1.8,
        color: hasError
            ? context.colors.error
            : isActive
            ? context.colors.primary
            : Colors.transparent,
      ),
    ),
    child: Text(digit, style: context.text.headlineSmall),
  );
}
