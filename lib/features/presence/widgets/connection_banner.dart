import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../models/user_presence_model.dart';
import '../providers/presence_provider.dart';

/// Says so when the live connection is gone for more than a moment.
class ConnectionBanner extends ConsumerStatefulWidget {
  const ConnectionBanner({super.key});

  static const Duration patience = Duration(seconds: 4);

  @override
  ConsumerState<ConnectionBanner> createState() => _ConnectionBannerState();
}

class _ConnectionBannerState extends ConsumerState<ConnectionBanner> {
  Timer? _timer;
  bool _isVisible = false;

  @override
  void initState() {
    super.initState();
    _follow(ref.read(presenceProvider));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _follow(ConnectionStatus status) {
    if (status == ConnectionStatus.online) {
      _timer?.cancel();
      _timer = null;
      if (_isVisible) setState(() => _isVisible = false);
    } else {
      _timer ??= Timer(ConnectionBanner.patience, () {
        if (mounted) setState(() => _isVisible = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(presenceProvider, (_, next) => _follow(next));
    return AnimatedSize(
      duration: AppMotion.medium,
      child: _isVisible
          ? Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                color: context.palette.tint,
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Reconnecting…',
                  textAlign: TextAlign.center,
                  style: context.text.labelMedium?.copyWith(
                    color: context.palette.accentText,
                  ),
                ),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }
}
