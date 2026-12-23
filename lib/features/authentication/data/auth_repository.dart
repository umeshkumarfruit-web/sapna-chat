import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../services/supabase_service.dart';

/// The signed-in account. Phone number and email are private to their owner.
@immutable
class AuthUser {
  const AuthUser({required this.id, required this.phone, this.email = ''});

  final String id;

  /// Empty for people who sign in with Google.
  final String phone;
  final String email;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.id == id &&
      other.phone == phone &&
      other.email == email;

  @override
  int get hashCode => Object.hash(id, phone, email);
}

abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// Emits whenever someone signs in or out, or the session ends.
  Stream<AuthUser?> get changes;

  /// Opens Google's page. [changes] reports the session once they are back.
  Future<void> signInWithGoogle();

  /// Sends a code by SMS. With [createAccount] false, unknown numbers fail.
  Future<void> requestCode(String phone, {required bool createAccount});

  Future<AuthUser> verifyCode(String phone, String code);

  Future<void> signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  static AuthUser? _user(Session? session) {
    final user = session?.user;
    if (user == null) return null;
    final phone = user.phone ?? '';
    return AuthUser(
      id: user.id,
      phone: phone.isEmpty || phone.startsWith('+') ? phone : '+$phone',
      email: user.email ?? '',
    );
  }

  @override
  AuthUser? get currentUser => _user(_client.auth.currentSession);

  @override
  Stream<AuthUser?> get changes => _client.auth.onAuthStateChange
      .map((state) => _user(state.session))
      // A failed background refresh is retried by the client. The session is
      // only over when a signed-out event says so.
      .handleError((Object _) {});

  @override
  Future<void> signInWithGoogle() => guardRequest(() async {
    final opened = await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb
          ? '${Uri.base.origin}${Uri.base.path}'
          : SupabaseConfig.appCallback,
      queryParams: const {'prompt': 'select_account'},
    );
    if (!opened) throw const AppException(AppErrorType.signInFailed);
  });

  @override
  Future<void> requestCode(String phone, {required bool createAccount}) =>
      guardRequest(
        () => _client.auth.signInWithOtp(
          phone: phone,
          shouldCreateUser: createAccount,
        ),
      );

  @override
  Future<AuthUser> verifyCode(String phone, String code) =>
      guardRequest(() async {
        final response = await _client.auth.verifyOTP(
          phone: phone,
          token: code,
          type: OtpType.sms,
        );
        final user = _user(response.session);
        if (user == null) throw const AppException(AppErrorType.otpInvalid);
        return user;
      });

  @override
  Future<void> signOut() async {
    try {
      await guardRequest(
        () => _client.auth.signOut(),
        timeout: const Duration(seconds: 8),
      );
    } on AppException {
      // The client clears the saved session first, so this device is signed
      // out even when the server could not be told.
      if (_client.auth.currentSession != null) rethrow;
    }
  }
}
