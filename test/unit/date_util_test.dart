import 'package:billkaro/utils/date_util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatting (UTC -> IST)', () {
    test('formatDate / formatTime convert UTC to IST', () {
      // 20:00 UTC = 01:30 IST next day
      const iso = '2026-03-10T20:00:00.000Z';
      expect(formatDate(iso), '11 Mar 2026');
      expect(formatTime(iso), '01:30 AM');
    });
    test('null / empty / invalid -> empty string', () {
      expect(formatDate(null), '');
      expect(formatDate(''), '');
      expect(formatDate('not-a-date'), '');
    });
    test('formatDateTimeForDisplay keeps local times', () {
      expect(formatDateTimeForDisplay(DateTime(2026, 1, 2, 9, 5), 'dd/MM HH:mm'), '02/01 09:05');
    });
  });

  group('IST day boundaries', () {
    test('startOfIstDayAsUtcInstant is 18:30 UTC previous day', () {
      expect(startOfIstDayAsUtcInstant(DateTime(2026, 5, 10)),
          DateTime.utc(2026, 5, 9, 18, 30));
    });
    test('endOfIstDayExclusiveUtc is +1 day', () {
      expect(endOfIstDayExclusiveUtc(DateTime(2026, 5, 10)),
          DateTime.utc(2026, 5, 10, 18, 30));
    });
    test('orderCreatedAtToIstDateOnly rolls over midnight', () {
      expect(orderCreatedAtToIstDateOnly('2026-05-09T19:00:00Z'), DateTime(2026, 5, 10));
    });
    test('isOrderCreatedAtInIstRange edges', () {
      final d = DateTime(2026, 5, 10);
      expect(isOrderCreatedAtInIstRange('2026-05-09T18:30:00Z', d, d), isTrue);
      expect(isOrderCreatedAtInIstRange('2026-05-09T18:29:59Z', d, d), isFalse);
      expect(isOrderCreatedAtInIstRange('2026-05-10T18:30:00Z', d, d), isFalse);
    });
  });

  group('periods', () {
    test('istMondayOfWeek', () {
      expect(istMondayOfWeek(DateTime(2026, 12, 12)), DateTime(2026, 12, 7)); // Sat -> Mon
      expect(istMondayOfWeek(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
    });
    test('calendar quarter range', () {
      final r = istCalendarQuarterRange(DateTime(2026, 8, 15));
      expect(r.start, DateTime(2026, 7, 1));
      expect(r.end, DateTime(2026, 9, 30));
      expect(istEndOfCalendarQuarter(DateTime(2026, 11, 1)), DateTime(2026, 12, 31));
    });
    test('istDateRangeForPeriod', () {
      expect(istDateRangeForPeriod('All'), isNull);
      expect(istDateRangeForPeriod('bogus'), isNull);
      final today = todayIstDateOnly();
      expect(istDateRangeForPeriod('Today')!.start, today);
      final week = istDateRangeForPeriod('This Week')!;
      expect(week.end.difference(week.start).inDays, 6);
      expect(week.start.weekday, DateTime.monday);
      final year = istDateRangeForPeriod('This Year')!;
      expect(year.start, DateTime(today.year, 1, 1));
      expect(year.end, DateTime(today.year, 12, 31));
    });
    test('formatIstDateForApi', () {
      expect(formatIstDateForApi(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
    });
  });
}
