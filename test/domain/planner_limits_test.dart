import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/care_planner.dart';

import 'care_planner_test.dart' show item, monday, randomHome, text;

import 'package:plantcare/domain/care_rule.dart';

/// 10,000 random homes, in parts that show how far a failure is.
void main() {
  for (var part = 0; part < 10; part++) {
    test('limits hold in random homes, part ${part + 1} of 10', () {
      final random = Random(100 + part);
      for (var home = 0; home < 1000; home++) {
        final items = randomHome(random, 1 + random.nextInt(14));
        final preferences = PlanPreferences(
          closeness: Closeness.values[random.nextInt(3)],
          isGrouped: random.nextInt(5) > 0,
          blockedWeekdays: {
            for (var i = random.nextInt(8); i > 0; i--) 1 + random.nextInt(7),
          },
        );
        final plan = planCare(
          items: items,
          today: monday,
          preferences: preferences,
        );

        final rules = {for (final one in items) one.id: one.rule};
        final windows = {
          for (final one in items) one.id: one.morning.window(one.rule),
        };
        for (final round in plan.rounds) {
          expect(round.care, isNotEmpty);
          for (final care in round.care) {
            final window = windows[care.id]!;
            final where = '$care, window $window, home $home';
            expect(care.window, window, reason: where);
            expect(care.day < window.earliest, isFalse, reason: where);
            if (care.day > window.latest) {
              // Only what was overdue already, and then at once.
              expect(care.day, monday, reason: where);
              expect(care.reason, PlanReason.overdue, reason: where);
            }
            windows[care.id] = rules[care.id]!.after(care.day);
          }
        }
        // Nothing that has to happen in these eight days is missing.
        for (final one in items) {
          if (one.rule.isDaily()) continue;
          expect(
            windows[one.id]!.latest < monday + 8,
            isFalse,
            reason: '${one.id} is missing in home $home\n${text(plan)}',
          );
        }

        final shuffled = planCare(
          items: [...items]..shuffle(random),
          today: monday,
          preferences: preferences,
        );
        expect(text(shuffled), text(plan));
      }
    });
  }

  test('300 plants are planned quickly', () {
    final random = Random(9);
    final items = [
      for (var i = 0; i < 300; i++)
        item(
          'p$i',
          CheckRule(Dryness.surface, days: 5 + random.nextDouble() * 15),
          // Due all through the week, so few sets of days end early.
          ago: random.nextInt(3),
          room: 'room${random.nextInt(10)}',
        ),
    ];
    planCare(items: items, today: monday);
    final watch = Stopwatch()..start();
    for (var i = 0; i < 5; i++) {
      planCare(items: items, today: monday);
    }
    final each = watch.elapsedMilliseconds / 5;
    printOnFailure('$each ms');
    // Generous, as test machines are slow. docs/SCHEDULING_ENGINE.md has the
    // goal for phones.
    expect(each, lessThan(500));
    // ignore: avoid_print
    print('300 plants: $each ms per plan');
  });
}
