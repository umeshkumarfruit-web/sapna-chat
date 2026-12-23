import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sapna_chat/core/config/environment_config.dart';
import 'package:sapna_chat/core/config/supabase_config.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/core/router/auth_redirect.dart';
import 'package:sapna_chat/core/utils/image_rules.dart';
import 'package:sapna_chat/features/authentication/data/countries.dart';
import 'package:sapna_chat/models/user_settings_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Configuration', () {
    ConfigurationProblem? check(
      String url,
      String key, [
      AppEnvironment environment = AppEnvironment.production,
    ]) => SupabaseConfig.check(url, key, environment: environment);
    String token(String role) =>
        'h.${base64Url.encode(utf8.encode('{"role":"$role"}'))}.s';
    const url = 'https://abc.supabase.co';

    test('accepts publishable keys and legacy anon tokens', () {
      expect(check(url, 'sb_publishable_abc'), isNull);
      expect(check(url, token('anon')), isNull);
    });

    test('refuses secret keys', () {
      expect(check(url, 'sb_secret_abc'), ConfigurationProblem.secretKey);
      expect(check(url, token('service_role')), ConfigurationProblem.secretKey);
    });

    test('explains missing, broken and insecure addresses', () {
      expect(check('', 'k'), ConfigurationProblem.missing);
      expect(check(url, ''), ConfigurationProblem.missing);
      expect(check('abc', 'k'), ConfigurationProblem.invalidUrl);
      const local = 'http://127.0.0.1:54321';
      expect(check(local, 'k'), ConfigurationProblem.insecureUrl);
      expect(check(local, 'k', AppEnvironment.development), isNull);
    });
  });

  test('only one-time codes from known addresses start a session', () {
    bool ok(String uri) => SupabaseConfig.isSignInReturn(Uri.parse(uri));
    expect(ok('https://someone.github.io/sapna-chat/?code=abc'), isTrue);
    expect(ok('${SupabaseConfig.appCallback}?code=abc'), isTrue);
    expect(ok('https://a.io/#access_token=x&refresh_token=y'), isFalse);
    expect(ok('com.sapnachat.app://elsewhere?code=abc'), isFalse);
    expect(ok('https://a.io/#/chats'), isFalse);
  });

  group('AppException', () {
    AppErrorType type(Object error) => AppException.from(error).type;

    test('sign-in errors', () {
      const codes = {
        'otp_expired': AppErrorType.otpInvalid,
        'otp_disabled': AppErrorType.accountNotFound,
        'over_sms_send_rate_limit': AppErrorType.rateLimited,
        'sms_send_failed': AppErrorType.smsFailed,
        'phone_provider_disabled': AppErrorType.signInDisabled,
        'refresh_token_not_found': AppErrorType.sessionExpired,
      };
      for (final MapEntry(key: code, value: expected) in codes.entries) {
        expect(type(AuthException('secret detail', code: code)), expected);
      }
      expect(
        type(const AuthException('x', statusCode: '429')),
        AppErrorType.rateLimited,
      );
      expect(type(AuthRetryableFetchException()), AppErrorType.network);
    });

    test('database and storage errors', () {
      expect(
        type(
          const PostgrestException(message: 'username_taken', code: 'P0001'),
        ),
        AppErrorType.usernameTaken,
      );
      expect(
        type(const PostgrestException(message: 'denied', code: '42501')),
        AppErrorType.unauthorized,
      );
      expect(
        type(const PostgrestException(message: 'expired', code: 'PGRST303')),
        AppErrorType.sessionExpired,
      );
      expect(
        type(const StorageException('big', statusCode: '413')),
        AppErrorType.imageTooLarge,
      );
      expect(type(http.ClientException('no route')), AppErrorType.network);
    });

    test('server text never reaches people', () {
      const leak = 'relation "auth.users" at line 12';
      for (final error in [
        const PostgrestException(message: leak, code: 'XX000'),
        const AuthException(leak),
        const StorageException(leak),
        Exception(leak),
      ]) {
        final shown = AppException.from(error);
        expect('${shown.message} $shown', isNot(contains('auth.users')));
      }
    });
  });

  group('ImageRules', () {
    Uint8List bytes(List<int> start, [int length = 64]) =>
        Uint8List(length)..setAll(0, start);

    test('reads the real type', () {
      expect(ImageRules.detect(bytes([0xFF, 0xD8, 0xFF])), ImageKind.jpeg);
      expect(
        ImageRules.detect(
          bytes([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]),
        ),
        ImageKind.webp,
      );
      expect(ImageRules.detect(bytes('GIF89a'.codeUnits)), isNull);
      expect(ImageRules.detect(Uint8List(0)), isNull);
    });

    test('refuses files over 5 MB', () {
      final big = bytes([0xFF, 0xD8, 0xFF], SupabaseConfig.maxAvatarBytes + 1);
      expect(
        () => ImageRules.requireAvatar(big),
        throwsA(const AppException(AppErrorType.imageTooLarge)),
      );
    });
  });

  test('numbers become international', () {
    final india = countries.first;
    expect(india.international('98 7654-3210'), '+919876543210');
    expect(india.international('09876543210'), '+919876543210');
    final italy = countries.firstWhere((c) => c.iso == 'IT');
    expect(italy.international('0612345678'), '+390612345678');
  });

  test('unknown values from the server fall back to the private choice', () {
    final settings = UserSettingsModel.fromRow(const {
      'last_seen_visibility': 'new_option',
    });
    expect(settings.lastSeen, Audience.nobody);
  });

  group('authRedirect', () {
    String? redirect(
      String location,
      SessionStage stage, {
      bool splashFinished = true,
      bool code = false,
      bool draft = false,
    }) => authRedirect(
      uri: Uri.parse(location),
      stage: stage,
      splashFinished: splashFinished,
      hasCodeRequest: code,
      hasProfileDraft: draft,
    );

    test('the splash finishes before anything else', () {
      for (final stage in SessionStage.values) {
        expect(
          redirect(AppRoutes.splash, stage, splashFinished: false),
          isNull,
        );
      }
    });

    test('a refreshed page waits for the profile, then reopens', () {
      final wait = redirect('/chats/kabir', SessionStage.loadingProfile)!;
      expect(Uri.parse(wait).path, AppRoutes.splash);
      expect(redirect(wait, SessionStage.ready), '/chats/kabir');
    });

    test('only paths inside the app are followed', () {
      for (final from in [
        'https://evil.example',
        '//evil.example',
        '/splash',
      ]) {
        final uri = Uri(path: '/splash', queryParameters: {'from': from});
        expect(redirect('$uri', SessionStage.ready), AppRoutes.chats);
      }
    });

    test('no rule sends anyone in circles', () {
      for (final stage in SessionStage.values) {
        for (final code in [true, false]) {
          for (final start in [
            '/splash', '/login', '/signup', '/otp', '/onboarding', //
            '/setup/profile', '/setup/username', '/setup-required',
            '/profile-unavailable', '/chats', '/settings/privacy',
          ]) {
            var location = start;
            var hops = 0;
            while (true) {
              final next = redirect(location, stage, code: code, draft: code);
              if (next == null) break;
              location = next;
              expect(++hops, lessThan(4), reason: '$start, ${stage.name}');
            }
          }
        }
      }
    });
  });
}
