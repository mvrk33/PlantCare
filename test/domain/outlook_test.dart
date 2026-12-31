import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/outlook.dart';

import 'care_planner_test.dart' show item, monday, randomHome;

void main() {
  const balanced = PlanPreferences();

  test('begins with the plan itself, and stays within every window', () {
    final random = Random(11);
    for (var home = 0; home < 300; home++) {
      final items = randomHome(random, 1 + random.nextInt(12));
      final plan = planCare(items: items, today: monday);
      final days = outlook(
        items: items,
        today: monday,
        preferences: balanced,
        days: 70,
      );
      final sure = [
        for (final day in days)
          if (!day.isEstimate) '${day.day} ${day.ids}',
      ];
      expect(sure, [
        for (final round in plan.rounds)
          '${round.day} ${[for (final care in round.care) care.id]}',
      ]);
      final rules = {for (final one in items) one.id: one.rule};
      final windows = {
        for (final one in items) one.id: one.morning.window(one.rule),
      };
      CalendarDay? before;
      for (final day in days) {
        expect(before == null || day.day > before, isTrue);
        before = day.day;
        expect(day.day < monday + 70, isTrue);
        for (final id in day.ids) {
          final window = windows[id]!;
          expect(day.day < window.earliest, isFalse, reason: '$id home $home');
          if (day.day != monday) {
            expect(day.day > window.latest, isFalse, reason: '$id home $home');
          }
          windows[id] = rules[id]!.after(day.day);
        }
      }
      // Nobody is forgotten on the way.
      for (final one in items) {
        if (one.rule.isDaily()) continue;
        expect(windows[one.id]!.latest < monday + 60, isFalse);
      }
    }
  });

  test('an answer of today counts for what follows', () {
    final done = CareItem(
      id: 'fern',
      rule: IntervalRule(4, 5, 6),
      morning: CareState(since: monday + -9, last: monday + -6),
      now: CareState(since: monday + -9, last: monday),
    );
    final days = outlook(
      items: [done],
      today: monday,
      preferences: balanced,
      days: 30,
    );
    expect(days.map((day) => day.day.since(monday)), [0, 5, 10, 15, 20, 25]);
  });

  group('waiting', () {
    List<String> wait(List<CareItem> items, {int days = 8}) => [
      for (final day in waiting(
        items: items,
        today: monday,
        preferences: balanced,
        days: days,
      ))
        '${day.day.since(monday)} ${day.ids.join(' ')}',
    ];

    test('goes on until somebody does it, and grows', () {
      final found = wait([
        item('fern', IntervalRule(2, 2, 2)),
        item('cactus', IntervalRule(5, 5, 5)),
      ]);
      expect(found, [
        '2 fern',
        '3 fern',
        '4 fern',
        '5 cactus fern',
        '6 cactus fern',
        '7 cactus fern',
      ]);
    });

    test('what is done today is not asked for today', () {
      final now = CareState(since: monday, last: monday);
      final found = wait([
        CareItem(
          id: 'fern',
          rule: IntervalRule(3, 3, 3),
          morning: CareState(since: monday, last: monday + -3),
          now: now,
        ),
      ], days: 5);
      expect(found, ['3 fern', '4 fern']);
    });

    test('daily plants count too, and nothing means no day', () {
      expect(wait([item('seed', IntervalRule(1, 1, 1))], days: 3), [
        '1 seed',
        '2 seed',
      ]);
      expect(wait([item('cactus', IntervalRule(30, 30, 30))]), isEmpty);
    });

    test('fertiliser is no plant of its own', () {
      final found = wait([
        item('water', IntervalRule(4, 4, 4), ago: 4),
        item('feed', IntervalRule(30, 30, 30), ago: 40, within: 'water'),
      ], days: 1);
      expect(found, ['0 water']);
    });
  });

  test('two months for 200 plants take a moment only', () {
    final random = Random(4);
    final items = [
      for (var i = 0; i < 200; i++)
        item(
          'p$i',
          CheckRule(Dryness.surface, days: 4 + random.nextDouble() * 14),
          ago: random.nextInt(4),
          room: 'room${random.nextInt(8)}',
        ),
    ];
    final watch = Stopwatch()..start();
    outlook(items: items, today: monday, preferences: balanced, days: 90);
    final looked = watch.elapsedMilliseconds;
    waiting(items: items, today: monday, preferences: balanced, days: 14);
    // ignore: avoid_print
    print(
      '200 plants: outlook $looked ms, reminders '
      '${watch.elapsedMilliseconds - looked} ms',
    );
    expect(watch.elapsedMilliseconds, lessThan(4000));
  });
}
