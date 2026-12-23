import 'package:flutter_test/flutter_test.dart';
import 'package:sapna_chat/core/helpers/date_labels.dart';
import 'package:sapna_chat/core/utils/validators.dart';
import 'package:sapna_chat/features/authentication/data/countries.dart';
import 'package:sapna_chat/services/mock/sample_calls.dart';
import 'package:sapna_chat/services/mock/sample_stories.dart';
import 'package:sapna_chat/services/mock/sample_users.dart';

void main() {
  group('Validators', () {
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
      for (final good in ['Asha_01', 'abc', 'a' * 30, '___']) {
        expect(Validators.username(good), isNull, reason: good);
      }
      for (final bad in ['', 'ab', 'a.b.c', 'a b c', 'आशा', 'a' * 31]) {
        expect(Validators.username(bad), isNotNull, reason: bad);
      }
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
}
