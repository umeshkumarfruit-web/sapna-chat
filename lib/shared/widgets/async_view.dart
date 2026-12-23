import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import 'skeleton.dart';
import 'state_views.dart';

/// Loading skeleton, error with retry, or data, with a soft cross-fade.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    required this.value,
    required this.builder,
    required this.onRetry,
    this.errorMessage = 'This could not be loaded.',
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final String errorMessage;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.medium,
    child: switch (value) {
      AsyncValue<T>(hasValue: true, value: final T data) => KeyedSubtree(
        key: const ValueKey('data'),
        child: builder(data),
      ),
      AsyncError<T>() => ErrorState(message: errorMessage, onRetry: onRetry),
      _ => const SingleChildScrollView(
        key: ValueKey('loading'),
        physics: NeverScrollableScrollPhysics(),
        child: SkeletonList(),
      ),
    },
  );
}
