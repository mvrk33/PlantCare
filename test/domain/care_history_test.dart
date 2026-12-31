import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_rule.dart';

void main() {
  final start = CalendarDay(2027, 1, 4); // a Monday
  CareWindow days(int a, int b, int c) =>
      CareWindow(start + a, start + b, start + c);

  group('windows', () {
    test('weekday rules hit exactly their days', () {
      final rule = WeekdayRule({1, 4});
      expect(rule.after(start), days(3, 3, 3));
      expect(rule.after(start + 3), days(7, 7, 7));
      expect(rule.after(start, factor: 2), days(3, 3, 3));
    });

    test('a weekday that was missed stays due', () {
      final state = CareState(since: start);
      expect(state.window(WeekdayRule({1})), days(0, 0, 0));
      expect(state.window(WeekdayRule({2})), days(1, 1, 1));
    });

    test('interval and check rules', () {
      expect(IntervalRule(4, 5, 6).after(start), days(4, 5, 6));
      expect(IntervalRule(4, 5, 6).after(start, factor: 2), days(8, 10, 12));
      expect(
        CheckRule(Dryness.surface, days: 10).after(start),
        days(8, 10, 12),
      );
      expect(CheckRule(Dryness.full, days: 10).after(start), days(10, 10, 14));
      expect(CheckRule(Dryness.moist).after(start), days(2, 2, 2));
    });

    test('are always in order, for any numbers', () {
      final random = Random(1);
      for (var i = 0; i < 20000; i++) {
        final factor = 0.5 + random.nextDouble() * 1.5;
        final min = 1 + random.nextInt(20);
        final ideal = min + random.nextInt(10);
        final rules = [
          IntervalRule(min, ideal, ideal + random.nextInt(10)),
          CheckRule(
            Dryness.values[random.nextInt(4)],
            days: 0.4 + random.nextDouble() * 40,
          ),
        ];
        for (final rule in rules) {
          final w = rule.after(start, factor: factor);
          expect(w.earliest > start, isTrue);
          expect(w.earliest > w.ideal, isFalse, reason: '$w');
          expect(w.ideal > w.latest, isFalse, reason: '$w');
        }
      }
    });

    test('wrong rules are refused', () {
      expect(() => WeekdayRule({}), throwsArgumentError);
      expect(() => WeekdayRule({8}), throwsArgumentError);
      expect(() => IntervalRule(0, 1, 2), throwsArgumentError);
      expect(() => IntervalRule(5, 4, 6), throwsArgumentError);
      expect(() => CheckRule(Dryness.half, days: 0), throwsArgumentError);
    });

    test('many small factors cannot add up to a wild one', () {
      expect(dryingFactor(), 1);
      expect(dryingFactor(pot: 9, light: 9, season: 9, weather: 9), 2);
      expect(dryingFactor(pot: 0, light: 0, season: 0, weather: 0), 0.5);
    });
  });

  group('history', () {
    ({CareRule rule, CareState state}) run(
      List<CareEvent> events, {
      CareRule? rule,
      double factor = 1,
    }) => replay(
      rule ?? CheckRule(Dryness.surface, days: 10),
      events,
      since: start,
      factor: factor,
    );
    double learned(List<CareEvent> events, {double factor = 1}) =>
        (run(events, factor: factor).rule as CheckRule).days;

    test('the clock runs from the last time, also when entered later', () {
      final late = [CareEvent.done(start + 6), CareEvent.done(start)];
      expect(run(late).state.last, start + 6);
    });

    test('wet soil means no water, a check soon, and then a longer rhythm', () {
      final wet = run([
        CareEvent.done(start),
        CareEvent.stillMoist(start + 10),
      ]);
      expect(wet.state.last, start);
      expect(wet.state.notBefore, start + 13);
      expect((wet.rule as CheckRule).days, 10);
      final days = learned([
        CareEvent.done(start),
        CareEvent.stillMoist(start + 10),
        CareEvent.done(start + 14, soil: Soil.dry),
      ]);
      expect(days, closeTo(11.2, 1e-9));
    });

    test('very dry soil makes the rhythm shorter', () {
      final days = learned([
        CareEvent.done(start),
        CareEvent.done(start + 10, soil: Soil.veryDry),
      ]);
      expect(days, closeTo(9.4, 1e-9));
    });

    test('watering without an answer about the soil teaches nothing', () {
      expect(learned([CareEvent.done(start), CareEvent.done(start + 3)]), 10);
    });

    test('a skipped time teaches nothing', () {
      final days = learned([
        CareEvent.done(start),
        CareEvent.skipped(start + 5),
        CareEvent.done(start + 8, soil: Soil.veryDry),
      ]);
      expect(days, 10);
    });

    test('a season does not change what is known about the plant', () {
      // At twice the usual time, dry after 20 days is exactly as expected.
      final days = learned([
        CareEvent.done(start),
        CareEvent.done(start + 20, soil: Soil.dry),
      ], factor: 2);
      expect(days, 10);
    });

    test('postponing moves the day, and doing it clears that', () {
      final events = [
        CareEvent.done(start),
        CareEvent.postponed(start + 10, start + 15),
      ];
      expect(
        run(events).state.window(IntervalRule(9, 10, 11)),
        days(15, 15, 15),
      );
      events.add(CareEvent.done(start + 15));
      expect(run(events).state.notBefore, isNull);
    });

    test('what comes after a day can be left out', () {
      final all = [CareEvent.done(start), CareEvent.done(start + 5)];
      final before = replay(
        IntervalRule(4, 5, 6),
        all,
        since: start,
        until: start + 4,
      );
      expect(before.state.last, start);
    });

    test('learning finds the real rhythm and stays within limits', () {
      final random = Random(3);
      for (final real in [6.0, 9.0, 14.0, 20.0]) {
        final rule = CheckRule(Dryness.surface, days: real * 0.6);
        final events = [CareEvent.done(start)];
        var day = start;
        for (var i = 0; i < 25; i++) {
          final dry = real * (0.9 + random.nextDouble() * 0.2);
          final now = run(events, rule: rule);
          var check = now.state.window(now.rule).ideal;
          while (check.since(day) < 0.85 * dry) {
            events.add(CareEvent.stillMoist(check));
            check = run(events, rule: rule).state.notBefore!;
          }
          final isLate = check.since(day) > 1.2 * dry;
          events.add(
            CareEvent.done(check, soil: isLate ? Soil.veryDry : Soil.dry),
          );
          day = check;
        }
        final days = (run(events, rule: rule).rule as CheckRule).days;
        expect(days, closeTo(real, real * 0.2), reason: 'real rhythm $real');
      }
    });
  });
}
