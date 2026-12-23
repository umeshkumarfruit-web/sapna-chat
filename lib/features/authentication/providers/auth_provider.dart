import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_config.dart';
import '../../../core/config/environment_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../services/supabase_service.dart';

import '../data/auth_repository.dart';

@immutable
class AuthState {
  const AuthState({this.user, this.notice, this.isConfigured = true});

  final AuthUser? user;

  /// Shown once on the login screen, such as after a session ended.
  final String? notice;
  final bool isConfigured;

  bool get isSignedIn => user != null;
}

/// A code that is on its way to [phone].
@immutable
class CodeRequest {
  const CodeRequest({
    required this.phone,
    required this.isNewAccount,
    required this.sentAt,
  });

  final String phone;
  final bool isNewAccount;
  final DateTime sentAt;
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Whether the login pages offer codes by SMS beside Google.
final phoneLoginProvider = Provider<bool>(
  (ref) => EnvironmentConfig.phoneLogin,
);

final codeRequestProvider =
    NotifierProvider<CodeRequestController, CodeRequest?>(
      CodeRequestController.new,
    );

final userIdProvider = Provider<String?>(
  (ref) => ref.watch(authProvider.select((state) => state.user?.id)),
);

/// Follows Supabase's session. It is the only source of "signed in".
class AuthController extends Notifier<AuthState> {
  bool _isLeaving = false;

  @override
  AuthState build() {
    if (ref.watch(configurationProblemProvider) != null) {
      return const AuthState(isConfigured: false);
    }
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.changes.listen(_onChange);
    ref.onDispose(subscription.cancel);
    return AuthState(user: repository.currentUser);
  }

  void _onChange(AuthUser? user) {
    if (user == state.user) return;
    final ended = user == null && !_isLeaving;
    state = AuthState(
      user: user,
      notice: ended ? AppErrorType.sessionExpired.message : null,
    );
  }

  /// Screens call `signOutProvider`, which also tells others we are offline.
  Future<void> signOut() async {
    _isLeaving = true;
    try {
      await ref.read(authRepositoryProvider).signOut();
      state = const AuthState();
    } finally {
      _isLeaving = false;
    }
  }
}

class CodeRequestController extends Notifier<CodeRequest?> {
  @override
  CodeRequest? build() => null;

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  Future<void> send(String phone, {required bool isNewAccount}) async {
    await _auth.requestCode(phone, createAccount: isNewAccount);
    state = CodeRequest(
      phone: phone,
      isNewAccount: isNewAccount,
      sentAt: DateTime.now(),
    );
  }

  Future<void> resend() async {
    final request = state;
    if (request == null) return;
    await send(request.phone, isNewAccount: request.isNewAccount);
  }

  Future<void> verify(String code) async {
    final request = state;
    if (request == null) throw const AppException(AppErrorType.otpExpired);
    try {
      await _auth.verifyCode(request.phone, code);
    } on AppException catch (error) {
      // The server gives one answer for wrong and expired codes.
      final age = DateTime.now().difference(request.sentAt);
      if (error.type == AppErrorType.otpInvalid &&
          age > AppConfig.otpLifetime) {
        throw const AppException(AppErrorType.otpExpired);
      }
      rethrow;
    }
  }

  void clear() => state = null;
}
