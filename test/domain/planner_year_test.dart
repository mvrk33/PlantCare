import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';

import 'care_planner_test.dart' show monday;

/// The claims of docs/SCHEDULING_ENGINE.md, over a year in five homes each.
void main() {
  const kinds = [
    (2, 3, 4),
    (3, 4, 5),
    (5, 7, 9),
    (5, 7, 9),
    (7, 10, 13),
    (10, 14, 18),
    (14, 21, 30),
  ];

  ({double days, double waterings}) year(int plants, int rooms, bool grouped) {
    var days = 0;
    var waterings = 0;
    for (var seed = 0; seed < 5; seed++) {
      final random = Random(seed * 100 + plants);
      final rules = <IntervalRule>[];
      final room = <String>[];
      final last = <int>[];
      for (var i = 0; i < plants; i++) {
        final (a, b, c) = kinds[random.nextInt(kinds.length)];
        rules.add(IntervalRule(a, b, c));
        room.add('room${random.nextInt(rooms)}');
        last.add(-random.nextInt(b));
      }
      for (var t = 0; t < 364; t++) {
        final plan = planCare(
          today: monday + t,
          preferences: PlanPreferences(isGrouped: grouped),
          items: [
            for (var i = 0; i < plants; i++)
              CareItem(
                id: '$i',
                rule: rules[i],
                room: room[i],
                morning: CareState(since: monday, last: monday + last[i]),
              ),
          ],
        );
        if (plan.rounds.isEmpty || plan.rounds.first.day != monday + t) {
          continue;
        }
        days++;
        for (final care in plan.rounds.first.care) {
          final i = int.parse(care.id);
          final age = t - last[i];
          expect(age, inInclusiveRange(rules[i].min, rules[i].max));
          last[i] = t;
          waterings++;
        }
      }
    }
    return (days: days / 5 / 52, waterings: waterings / 5 / 52);
  }

  for (final (plants, rooms) in [(10, 3), (25, 5), (60, 8)]) {
    test('$plants plants: fewer care days, and no extra water', () {
      final alone = year(plants, rooms, false);
      final grouped = year(plants, rooms, true);
      // ignore: avoid_print
      print(
        '$plants plants: ${alone.days.toStringAsFixed(1)} care days a week '
        'alone, ${grouped.days.toStringAsFixed(1)} grouped, waterings '
        '${((grouped.waterings / alone.waterings - 1) * 100).toStringAsFixed(1)}%',
      );
      expect(grouped.days, lessThan(alone.days * 0.75));
      expect(grouped.waterings / alone.waterings, inInclusiveRange(0.95, 1.0));
    });
  }
}
