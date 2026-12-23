import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sapna_chat/core/theme/app_typography.dart';

/// Loads the bundled fonts first, so layouts are measured with real text.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await AppTypography.load();
  await testMain();
}
