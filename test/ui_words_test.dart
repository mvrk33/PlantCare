import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/ui/words.dart';

void main() {
  final today = CalendarDay(2027, 1, 20); // a Wednesday

  test('days', () {
    String words(int days) => dayWords(today + days, today);
    expect(
      [words(0), words(1), words(-1), words(3), words(7), words(-400)],
      [
        'Today',
        'Tomorrow',
        'Yesterday',
        'Saturday',
        '27 January',
        '16 December 2025',
      ],
    );
    expect(dayInside(today + 1, today), 'tomorrow');
    expect(dayInside(today + 3, today), 'Saturday');
    expect(shortWeekday(1), 'Mon');
  });

  test('there is help for every phone', () {
    for (final maker in ['samsung', 'Xiaomi', 'OnePlus', 'vivo', 'HONOR', '']) {
      expect(helpFor(maker), contains('Battery'));
    }
  });

  test('months, also around the turn of the year', () {
    expect(monthsWords([3, 4, 5, 9]), 'March to May and September');
    expect(monthsWords([1, 2, 11, 12]), 'November to February');
    expect(monthsWords([for (var m = 1; m < 13; m++) m]), 'All year');
    expect(monthsWords([]), '');
    expect(
      [sizeWords(60), sizeWords(200), sizeWords(150)],
      ['60 cm', '2 m', '1.5 m'],
    );
  });

  test('rules', () {
    expect(ruleWords(WeekdayRule({4, 1})), 'Every Monday and Thursday');
    expect(
      ruleWords(WeekdayRule({5, 1, 3})),
      'Every Monday, Wednesday and Friday',
    );
    expect(ruleWords(IntervalRule(1, 1, 1)), 'Every day');
    expect(
      ruleWords(CheckRule(Dryness.surface).withDays(5.4)),
      'Usually dry after 5 days',
    );
    expect(
      ruleWords(CheckRule(Dryness.surface)),
      'For now, a check after 4 days',
    );
  });

  test('reasons say how long a plant can wait', () {
    String words(PlanReason reason, int ideal, int latest) => reasonWords(
      PlannedCare(
        id: 'a/water',
        room: '',
        day: today,
        window: CareWindow(today + -1, today + ideal, today + latest),
        reason: reason,
      ),
      CheckRule(Dryness.surface),
      today,
    );
    expect(
      words(PlanReason.early, 1, 2),
      '1 day early, to join this round. Can wait until Friday.',
    );
    expect(words(PlanReason.usualDay, 0, 0), 'For now, a check after 4 days.');
    expect(words(PlanReason.overdue, -3, -2), 'Waiting since 18 January.');
  });
}
