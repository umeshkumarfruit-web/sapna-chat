import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sapna_chat/core/helpers/date_labels.dart';
import 'package:sapna_chat/core/utils/validators.dart';
import 'package:sapna_chat/features/authentication/data/countries.dart';
import 'package:sapna_chat/features/chats/controllers/chats_controller.dart';
import 'package:sapna_chat/providers/app_providers.dart';
import 'package:sapna_chat/services/mock/sample_calls.dart';
import 'package:sapna_chat/services/mock/sample_chats.dart';
import 'package:sapna_chat/services/mock/sample_stories.dart';
import 'package:sapna_chat/services/mock/sample_users.dart';
import 'package:sapna_chat/services/repositories/repositories.dart';

class _InstantChats implements ChatRepository {
  @override
  Future<ChatSnapshot> fetchChats() async => SampleChats.build();
}

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email('a.b+c@mail.example.in'), isNull);
      for (final bad in ['', 'a', 'a@b', 'a b@c.com', '@c.com']) {
        expect(Validators.email(bad), isNotNull, reason: bad);
      }
    });

    test('password needs 8 characters with letters and numbers', () {
      expect(Validators.password('chai1234'), isNull);
      for (final bad in ['', 'chai1', 'chaichai', '12345678']) {
        expect(Validators.password(bad), isNotNull, reason: bad);
      }
      expect(Validators.confirmPassword('x', 'y'), isNotNull);
      expect(Validators.confirmPassword('x', 'x'), isNull);
    });

    test('phone respects the country length', () {
      expect(
        Validators.phone('55501 00100', minLength: 10, maxLength: 10),
        isNull,
      );
      expect(
        Validators.phone('555', minLength: 10, maxLength: 10),
        'Enter a 10-digit mobile number',
      );
    });

    test('username', () {
      expect(Validators.username('aarav.s_1'), isNull);
      for (final bad in ['', 'ab', '1abc', 'Aarav', 'a b c', 'a' * 21]) {
        expect(Validators.username(bad), isNotNull, reason: bad);
      }
      expect(Validators.username('kabir', taken: {'kabir'}), isNotNull);
    });
  });

  group('DateLabels', () {
    final now = DateTime(2026, 3, 4, 10, 30);
    test('time', () {
      expect(DateLabels.time(DateTime(2026, 1, 1, 0, 5)), '12:05 AM');
      expect(DateLabels.time(DateTime(2026, 1, 1, 12)), '12:00 PM');
      expect(DateLabels.time(DateTime(2026, 1, 1, 21, 7)), '9:07 PM');
    });

    test('day', () {
      expect(DateLabels.day(now, now: now), 'Today');
      expect(
        DateLabels.day(DateTime(2026, 3, 3, 23, 59), now: now),
        'Yesterday',
      );
      expect(DateLabels.day(DateTime(2026, 3), now: now), 'Sunday');
      expect(DateLabels.day(DateTime(2026, 2, 20), now: now), '20 Feb');
      expect(DateLabels.day(DateTime(2025, 2, 20), now: now), '20 Feb 2025');
    });

    test('ago and duration', () {
      expect(DateLabels.ago(now, now: now), 'Just now');
      expect(
        DateLabels.ago(now.subtract(const Duration(minutes: 9)), now: now),
        '9 min ago',
      );
      expect(DateLabels.duration(const Duration(seconds: 725)), '12:05');
    });
  });

  group('Sample data', () {
    final ids = {
      SampleUsers.meId,
      for (final user in SampleUsers.others()) user.id,
    };

    test('refers only to known people', () {
      final data = SampleChats.build();
      for (final chat in data.chats) {
        expect(ids, containsAll(chat.memberIds));
        final messages = data.messages[chat.id]!;
        expect(messages, isNotEmpty, reason: chat.id);
        for (var i = 1; i < messages.length; i++) {
          expect(
            messages[i].sentAt.isBefore(messages[i - 1].sentAt),
            isFalse,
            reason: '${chat.id} is in time order',
          );
        }
      }
      expect(
        ids,
        containsAll({for (final g in SampleStories.build()) g.userId}),
      );
      expect(ids, containsAll({for (final c in SampleCalls.build()) c.userId}));
    });

    test('countries have a two-letter code and a flag', () {
      for (final country in countries) {
        expect(country.iso, hasLength(2));
        expect(country.flag.runes, hasLength(2));
        expect(country.min, lessThanOrEqualTo(country.max));
      }
      expect({for (final c in countries) c.iso}, hasLength(countries.length));
    });
  });

  group('ChatsController', () {
    late ProviderContainer container;
    late ChatsController chats;

    setUp(() async {
      container = ProviderContainer(
        overrides: [chatRepositoryProvider.overrideWithValue(_InstantChats())],
      );
      container.listen(chatsProvider, (_, _) {});
      await container.read(chatsProvider.future);
      chats = container.read(chatsProvider.notifier);
    });
    tearDown(() => container.dispose());

    test('orders pinned chats first, then newest first', () {
      final rows = container.read(chatRowsProvider(false));
      final firstLoose = rows.indexWhere((r) => !r.chat.isPinned);
      expect(rows.skip(firstLoose).any((r) => r.chat.isPinned), isFalse);
      final times = [for (final r in rows.skip(firstLoose)) r.last!.sentAt];
      expect(times, [...times]..sort((a, b) => b.compareTo(a)));
    });

    test('a new message moves its chat up', () {
      chats.sendText('sara', 'Hi');
      final loose = container
          .read(chatRowsProvider(false))
          .firstWhere((r) => !r.chat.isPinned);
      expect(loose.chat.id, 'sara');
    });

    test('the same reaction twice removes it', () {
      final id = container.read(messagesProvider('kabir')).first.id;
      chats.react('kabir', id, '👍');
      expect(container.read(messagesProvider('kabir')).first.reactions, {
        SampleUsers.meId: '👍',
      });
      chats.react('kabir', id, '👍');
      expect(
        container.read(messagesProvider('kabir')).first.reactions,
        isEmpty,
      );
    });

    test('archiving moves a chat between lists and unpins it', () {
      chats.toggleArchive('ananya');
      expect(
        container.read(chatRowsProvider(true)).map((r) => r.chat.id),
        contains('ananya'),
      );
      expect(container.read(chatProvider('ananya'))!.isPinned, isFalse);
    });

    test('clearing removes messages but keeps chats', () {
      chats.clearAll();
      expect(container.read(chatRowsProvider(false)), isNotEmpty);
      expect(container.read(messagesProvider('ananya')), isEmpty);
      expect(container.read(unreadChatsProvider), 0);
    });
  });
}
