import 'app_routes.dart';

/// Where the account stands, as far as navigation cares.
enum SessionStage {
  notConfigured,
  signedOut,

  /// Signed in, but the profile has not arrived yet.
  loadingProfile,

  /// Signed in, but the profile could not be loaded.
  profileFailed,
  needsProfile,
  ready,
}

/// Decides if [uri] may open. Returns another location, or null to allow it.
/// A pure function, so every rule can be tested without the app.
String? authRedirect({
  required Uri uri,
  required SessionStage stage,
  required bool splashFinished,
  required bool hasCodeRequest,
  required bool hasProfileDraft,
}) {
  final path = uri.path;
  final onSplash = path == AppRoutes.splash;
  if (onSplash && !splashFinished) return null;

  String? goTo(String target) => path == target ? null : target;
  final isEntry = const {
    AppRoutes.login,
    AppRoutes.signup,
    AppRoutes.otp,
  }.contains(path);

  switch (stage) {
    case SessionStage.notConfigured:
      return goTo(AppRoutes.setupRequired);

    case SessionStage.signedOut:
      if (onSplash) return AppRoutes.onboarding;
      if (path == AppRoutes.otp) return hasCodeRequest ? null : AppRoutes.login;
      return isEntry || path == AppRoutes.onboarding ? null : AppRoutes.login;

    case SessionStage.loadingProfile:
      // The code screen shows its own progress. Others wait on the splash and
      // continue to where they were going.
      if (onSplash || isEntry) return null;
      return AppRoutes.splashThen(uri.toString());

    case SessionStage.profileFailed:
      return goTo(AppRoutes.profileUnavailable);

    case SessionStage.needsProfile:
      if (path == AppRoutes.usernameSetup && hasProfileDraft) return null;
      return goTo(AppRoutes.profileSetup);

    case SessionStage.ready:
      final isGate =
          onSplash ||
          isEntry ||
          path == AppRoutes.onboarding ||
          path == AppRoutes.profileSetup ||
          path == AppRoutes.usernameSetup ||
          path == AppRoutes.profileUnavailable ||
          path == AppRoutes.setupRequired;
      if (!isGate) return null;
      return onSplash ? AppRoutes.afterSplash(uri) : AppRoutes.chats;
  }
}
