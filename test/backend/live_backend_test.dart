import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sapna_chat/core/config/environment_config.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/authentication/data/auth_repository.dart';
import 'package:sapna_chat/features/presence/data/presence_repository.dart';
import 'package:sapna_chat/features/profile/data/profile_repository.dart';
import 'package:sapna_chat/features/settings/data/settings_repository.dart';
import 'package:sapna_chat/models/user_presence_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/live_http.dart';

/// Runs the app's real repositories against a real Supabase, as two people.
/// Skipped unless keys and two test numbers are given. Never use production:
/// it changes the two test accounts. See AUTHENTICATION_SETUP.md.
const String _phoneA = String.fromEnvironment('TEST_PHONE_A');
const String _phoneB = String.fromEnvironment('TEST_PHONE_B');
const String _otp = String.fromEnvironment('TEST_OTP');

/// In a browser, clients of one address share a session between tabs. A second
/// address, such as localhost beside 127.0.0.1, keeps the two people apart.
const String _urlB = String.fromEnvironment('TEST_SUPABASE_URL_B');

class _Person {
  _Person(this.client)
    : auth = SupabaseAuthRepository(client),
      profiles = SupabaseProfileRepository(client),
      settings = SupabaseSettingsRepository(client),
      presence = SupabasePresenceRepository(client);

  final SupabaseClient client;
  final AuthRepository auth;
  final ProfileRepository profiles;
  final SettingsRepository settings;
  final PresenceRepository presence;
  late String id;

  static Future<_Person> signIn(String phone, {String? url}) async {
    final person = _Person(newClient(url));
    // The server allows one code per number every few seconds.
    for (var attempt = 0; ; attempt++) {
      try {
        await person.auth.requestCode(phone, createAccount: true);
        break;
      } on AppException catch (error) {
        if (error.type != AppErrorType.rateLimited || attempt == 15) rethrow;
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }
    person.id = (await person.auth.verifyCode(phone, _otp)).id;
    return person;
  }

  static SupabaseClient newClient([String? url]) => SupabaseClient(
    url ?? EnvironmentConfig.supabaseUrl,
    EnvironmentConfig.supabasePublishableKey,
    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      autoRefreshToken: false,
    ),
  );
}

Matcher _fails(AppErrorType type) => throwsA(AppException(type));

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  final canRun =
      EnvironmentConfig.supabaseUrl.isNotEmpty &&
      _phoneA.isNotEmpty &&
      _phoneB.isNotEmpty &&
      _otp.isNotEmpty;

  group(
    'Live backend',
    skip: canRun ? false : 'No test backend configured',
    () {
      late _Person a;
      late _Person b;
      final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);

      setUpAll(() async {
        allowRealHttp();
        a = await _Person.signIn(_phoneA);
        b = await _Person.signIn(_phoneB, url: _urlB);
      });
      tearDownAll(() async {
        await a.client.dispose();
        await b.client.dispose();
      });

      test('two numbers are two accounts', () {
        expect(a.id, isNot(b.id));
        expect(a.auth.currentUser!.phone, startsWith('+'));
      });

      test('a wrong code creates no session', () async {
        final stranger = _Person(_Person.newClient());
        await expectLater(
          stranger.auth.verifyCode(_phoneA, '999999'),
          _fails(AppErrorType.otpInvalid),
        );
        expect(stranger.auth.currentUser, isNull);
        await stranger.client.dispose();
      });

      test('login refuses a number without an account', () async {
        final stranger = _Person(_Person.newClient());
        await expectLater(
          stranger.auth.requestCode('+915550199999', createAccount: false),
          _fails(AppErrorType.accountNotFound),
        );
        await stranger.client.dispose();
      });

      test(
        'profiles are completed, and names are unique in any case',
        () async {
          final name = 'Asha_$stamp';
          final saved = await a.profiles.complete(
            name: 'Asha Iyer',
            username: name,
            bio: 'Hello',
            avatarPath: null,
          );
          expect(saved.username, name);
          expect(saved.isComplete, isTrue);
          expect(
            await b.profiles.checkUsername(name.toUpperCase()),
            UsernameStatus.taken,
          );
          await expectLater(
            b.profiles.complete(
              name: 'Bilal',
              username: name.toLowerCase(),
              bio: '',
              avatarPath: null,
            ),
            _fails(AppErrorType.usernameTaken),
          );
          await expectLater(
            b.profiles.changeUsername('Admin'),
            _fails(AppErrorType.usernameReserved),
          );
          await b.profiles.complete(
            name: 'Bilal Khan',
            username: 'bilal_$stamp',
            bio: '',
            avatarPath: null,
          );
        },
      );

      test('editing changes the profile and its timestamp', () async {
        Future<String> updatedAt() async =>
            (await a.client
                    .from('profiles')
                    .select('updated_at')
                    .single())['updated_at']
                as String;
        final before = await updatedAt();
        final saved = await a.profiles.updateDetails(
          a.id,
          name: 'Asha R. Iyer',
          bio: 'Edited',
        );
        expect(saved.name, 'Asha R. Iyer');
        expect(await updatedAt(), isNot(before));
        expect((await a.profiles.fetch(a.id)).about, 'Edited');
        await expectLater(
          a.profiles.updateDetails(a.id, name: 'Asha', bio: 'x' * 121),
          _fails(AppErrorType.profileInvalid),
        );
      });

      test('changing a username is remembered', () async {
        await b.profiles.changeUsername('bilal2_$stamp');
        final rows = await b.client
            .from('username_history')
            .select('old_username, new_username')
            .eq('new_username', 'bilal2_$stamp');
        expect(rows.single['old_username'], 'bilal_$stamp');
        expect(
          await a.client.from('username_history').select().eq('user_id', b.id),
          isEmpty,
        );
      });

      test('pictures: upload, replace, delete, and nobody else can', () async {
        final first = await a.profiles.uploadAvatar(a.id, _png);
        final user = await a.profiles.setAvatar(a.id, first);
        Future<int> status(String url) async =>
            (await http.get(Uri.parse(url))).statusCode;
        expect(await status(user.avatar), 200);

        final second = await a.profiles.uploadAvatar(a.id, _png);
        expect(second, isNot(first));

        // B tries to delete, overwrite and add in A's folder.
        await b.profiles.deleteAvatar(second);
        final files = a.client.storage.from('avatars');
        expect(await status(files.getPublicUrl(second)), 200);
        await expectLater(
          b.profiles.uploadAvatar(a.id, _png),
          _fails(AppErrorType.unauthorized),
        );
        await expectLater(
          b.client.storage.from('avatars').updateBinary(second, _png),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          b.profiles.setAvatar(b.id, second),
          _fails(AppErrorType.profileInvalid),
        );

        // The server checks type and size too, not only the app.
        await expectLater(
          files.uploadBinary(
            '${a.id}/fake.png',
            Uint8List.fromList('<svg/>'.codeUnits),
            fileOptions: const FileOptions(contentType: 'image/svg+xml'),
          ),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          files.uploadBinary(
            '${a.id}/huge.png',
            Uint8List(5 * 1024 * 1024 + 1)..setAll(0, _png),
            fileOptions: const FileOptions(contentType: 'image/png'),
          ),
          throwsA(isA<StorageException>()),
        );

        await a.profiles.setAvatar(a.id, second);
        await a.profiles.deleteAvatar(first);
        expect(await status(files.getPublicUrl(first)), isNot(200));
        final cleared = await a.profiles.setAvatar(a.id, null);
        await a.profiles.deleteAvatar(second);
        expect(cleared.avatar, isEmpty);
        expect(await status(files.getPublicUrl(second)), isNot(200));
      });

      test('settings are saved, and closed to others', () async {
        final saved = await a.settings.update(a.id, {'theme': 'dark'});
        expect(saved.theme.name, 'dark');
        expect((await a.settings.fetch(a.id)).theme.name, 'dark');
        await expectLater(
          b.settings.update(a.id, {'theme': 'light'}),
          _fails(AppErrorType.unauthorized),
        );
        await expectLater(b.settings.fetch(a.id), throwsA(isA<AppException>()));
        expect((await a.settings.fetch(a.id)).theme.name, 'dark');
        await a.settings.update(a.id, {'theme': 'light'});
      });

      test("one account cannot read or change another's rows", () async {
        expect(
          await b.client.from('profiles').select().eq('id', a.id),
          isEmpty,
        );
        expect(
          await b.client.from('user_presence').select().eq('user_id', a.id),
          isEmpty,
        );
        await expectLater(
          b.profiles.updateDetails(a.id, name: 'Hacked', bio: ''),
          _fails(AppErrorType.unauthorized),
        );
        await expectLater(
          b.settings.requestDeletion(a.id),
          _fails(AppErrorType.unauthorized),
        );
        final card = await b.client.rpc<List<dynamic>>(
          'get_public_profiles',
          params: {
            'user_ids': [a.id],
          },
        );
        final keys = (card.single as Map).keys;
        expect(keys, isNot(contains('phone')));
        expect((await a.profiles.fetch(a.id)).name, 'Asha R. Iyer');
      });

      test('signed-out visitors read nothing', () async {
        final visitor = _Person.newClient();
        for (final table in [
          'profiles', 'user_settings', 'user_presence', //
          'user_devices', 'username_history', 'account_deletion_requests',
        ]) {
          await expectLater(
            visitor.from(table).select(),
            throwsA(isA<PostgrestException>()),
            reason: table,
          );
        }
        await visitor.dispose();
      });

      test('deletion is requested once and can be cancelled', () async {
        await b.settings.requestDeletion(b.id);
        expect(await b.settings.hasDeletionRequest(b.id), isTrue);
        expect(await a.settings.hasDeletionRequest(b.id), isFalse);
        await expectLater(
          b.settings.requestDeletion(b.id),
          _fails(AppErrorType.requestExists),
        );
        await b.settings.cancelDeletion();
        expect(await b.settings.hasDeletionRequest(b.id), isFalse);
      });

      test('presence shows and hides people correctly', () async {
        await a.settings.update(a.id, {'last_seen_visibility': 'everyone'});
        final seen = <bool>[];
        final watch = b.presence.watch(a.id).listen(seen.add);
        final statuses = <ConnectionStatus>[];
        final online = a.presence.announce(a.id).listen(statuses.add);
        Future<void> until(bool Function() ready) async {
          for (var i = 0; i < 100 && !ready(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          expect(ready(), isTrue);
        }

        await until(() => statuses.contains(ConnectionStatus.online));
        await until(() => seen.lastOrNull ?? false);
        await a.presence.touch(online: true);
        expect(await b.presence.lastSeen([a.id]), contains(a.id));

        await online.cancel();
        await until(() => seen.last == false);

        await a.settings.update(a.id, {'last_seen_visibility': 'nobody'});
        expect(await b.presence.lastSeen([a.id]), isEmpty);
        await watch.cancel();
      });

      test('signing out closes the account on this device', () async {
        final other = await _Person.signIn(_phoneA);
        await other.auth.signOut();
        expect(other.auth.currentUser, isNull);
        await expectLater(
          other.profiles.fetch(other.id),
          throwsA(isA<AppException>()),
        );
      });
    },
  );
}
