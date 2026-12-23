import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import '../../core/extensions/context_extensions.dart';

/// A form-level error that slides open, and is read out when it appears.
class FormMessage extends StatelessWidget {
  const FormMessage(this.message, {this.isCentered = false, super.key});

  final String? message;
  final bool isCentered;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.fast,
    alignment: Alignment.topCenter,
    child: message == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: isCentered
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 19,
                    color: context.colors.error,
                  ),
                  Flexible(
                    child: Text(
                      message!,
                      style: context.text.bodySmall?.copyWith(
                        fontSize: 14,
                        color: context.colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}
