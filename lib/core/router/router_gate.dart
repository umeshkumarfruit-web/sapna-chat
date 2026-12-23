import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/authentication/providers/auth_provider.dart';
import '../../features/profile/providers/profile_provider.dart';
import 'auth_redirect.dart';

/// Turns true once the splash animation has had its moment.
final splashFinishedProvider = NotifierProvider<SplashFinished, bool>(
  SplashFinished.new,
);

class SplashFinished extends Notifier<bool> {
  @override
  bool build() => false;

  void finish() => state = true;
}

final sessionStageProvider = Provider<SessionStage>((ref) {
  final auth = ref.watch(authProvider);
  if (!auth.isConfigured) return SessionStage.notConfigured;
  if (!auth.isSignedIn) return SessionStage.signedOut;
  final profile = ref.watch(profileProvider);
  final user = profile.value;
  // A value from the previous account does not count.
  if (user != null && user.id == auth.user!.id) {
    return user.isComplete ? SessionStage.ready : SessionStage.needsProfile;
  }
  return profile.hasError && !profile.isLoading
      ? SessionStage.profileFailed
      : SessionStage.loadingProfile;
});

/// Tells GoRouter to check its redirect again when any of its inputs change.
class RouterGate extends ChangeNotifier {
  RouterGate(this._ref) {
    _ref
      ..listen(sessionStageProvider, (_, _) => notifyListeners())
      ..listen(splashFinishedProvider, (_, _) => notifyListeners());
  }

  final Ref _ref;

  String? redirect(Uri uri) => authRedirect(
    uri: uri,
    stage: _ref.read(sessionStageProvider),
    splashFinished: _ref.read(splashFinishedProvider),
    hasCodeRequest: _ref.read(codeRequestProvider) != null,
    hasProfileDraft: _ref.read(profileDraftProvider) != null,
  );
}
