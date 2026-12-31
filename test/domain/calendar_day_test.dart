import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';

void main() {
  test('reads and writes days', () {
    expect(CalendarDay(2026, 12, 31).toString(), '2026-12-31');
    expect(CalendarDay.tryParse('2028-02-29'), CalendarDay(2028, 2, 29));
    for (final wrong in ['2027-02-29', '2026-13-01', '2026-1-1', '', 'x']) {
      expect(CalendarDay.tryParse(wrong), isNull, reason: wrong);
    }
  });

  test('counts across months, leap days and years', () {
    expect(CalendarDay(2028, 2, 28) + 2, CalendarDay(2028, 3, 1));
    expect(CalendarDay(2027, 2, 28) + 1, CalendarDay(2027, 3, 1));
    expect(CalendarDay(2027, 1, 1).since(CalendarDay(2026, 1, 1)), 365);
  });

  test('agrees with DateTime on every day of 60 years', () {
    var day = CalendarDay(1969, 1, 1);
    for (var i = 0; i < 365 * 60; i++, day += 1) {
      final utc = DateTime.utc(1969, 1, 1 + i);
      expect(
        (day.year, day.month, day.dayOfMonth, day.weekday),
        (utc.year, utc.month, utc.day, utc.weekday),
      );
    }
  });

  test('late in the evening is still the same day', () {
    expect(
      CalendarDay.of(DateTime(2026, 12, 31, 23, 59)),
      CalendarDay(2026, 12, 31),
    );
  });
}
