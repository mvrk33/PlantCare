import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';

final monday = CalendarDay(2027, 1, 4);

CareItem item(
  String id,
  CareRule rule, {
  int ago = 0,
  String room = 'a',
  String? within,
  CareState? now,
}) => CareItem(
  id: id,
  rule: rule,
  room: room,
  within: within,
  now: now,
  morning: CareState(since: monday + -100, last: monday + -ago),
);

String text(CarePlan plan) => [
  'daily ${plan.daily}',
  for (final round in plan.rounds) '${round.day} ${round.care}',
  for (final c in plan.conflicts) 'conflict ${c.day} ${c.ids}',
].join('\n');

void main() {
  CarePlan plan(
    List<CareItem> items, [
    PlanPreferences preferences = const PlanPreferences(),
  ]) => planCare(items: items, today: monday, preferences: preferences);

  test('nothing to plan', () {
    expect(plan([]).rounds, isEmpty);
    expect(plan([]).daily, isEmpty);
  });

  test('a plant alone comes on its ideal day', () {
    for (var ideal = 2; ideal <= 12; ideal++) {
      for (final closeness in Closeness.values) {
        final result = plan([
          item('a', IntervalRule((ideal * 0.8).ceil(), ideal, ideal + 2)),
        ], PlanPreferences(closeness: closeness));
        for (final round in result.rounds) {
          expect(
            round.care.single.reason,
            PlanReason.usualDay,
            reason: 'every $ideal days, ${closeness.name}',
          );
        }
      }
    }
  });

  test('plants that suit each other share a day', () {
    final result = plan([
      item('basil', IntervalRule(3, 4, 5), ago: 2),
      item('mint', IntervalRule(4, 5, 6), ago: 2),
    ], const PlanPreferences(closeness: Closeness.fewerDays));
    expect(result.rounds.first.care, hasLength(2));
  });

  test('daily care is kept apart, so that it does not hide the plan', () {
    final result = plan([
      item('seedling', IntervalRule(1, 1, 1), ago: 1),
      item('fern', IntervalRule(4, 5, 6), ago: 1),
    ]);
    expect(result.daily.single.reason, PlanReason.daily);
    expect(result.rounds.first.day, monday + 4);
    expect(result.rounds.expand((r) => r.care).map((c) => c.id), {'fern'});
  });

  test('daily care that is done already is not asked for again', () {
    expect(plan([item('s', IntervalRule(1, 1, 1))]).daily, isEmpty);
  });

  test('what is overdue comes today', () {
    final care = plan([item('fern', IntervalRule(4, 5, 6), ago: 20)])
        .rounds
        .first
        .care
        .single;
    expect((care.day, care.reason), (monday, PlanReason.overdue));
  });

  test('a new plant comes today', () {
    final result = plan([
      CareItem(
        id: 'new',
        rule: CheckRule(Dryness.half),
        morning: CareState(since: monday),
      ),
    ]);
    expect(result.rounds.first.care.single.reason, PlanReason.firstTime);
  });

  test('fixed weekdays never move, whatever else is planned', () {
    final result = plan([
      item('fixed', WeekdayRule({3}), ago: 5),
      item('b', IntervalRule(1, 2, 3), ago: 1),
      item('c', IntervalRule(5, 7, 9), ago: 6),
    ]);
    final fixed = result.rounds
        .expand((r) => r.care)
        .where((c) => c.id == 'fixed');
    expect(fixed.map((c) => c.day.weekday), everyElement(3));
    expect(fixed.single.reason, PlanReason.fixedDay);
  });

  test('blocked days are avoided when the plants allow it', () {
    final result = plan([
      item('b', IntervalRule(5, 7, 9), ago: 7),
      item('c', IntervalRule(5, 7, 9), ago: 6),
    ], const PlanPreferences(blockedWeekdays: {1, 2}));
    expect(result.rounds.first.day, monday + 2);
    expect(result.conflicts, isEmpty);
  });

  test('a plant that cannot wait is cared for, and named', () {
    final result = plan([
      item('cactus', IntervalRule(12, 14, 20), ago: 13),
      item('fern', IntervalRule(2, 2, 2), ago: 2),
    ], const PlanPreferences(blockedWeekdays: {1, 2, 3, 4, 5, 7}));
    expect(result.rounds.first.day, monday);
    expect(result.conflicts.first.day, monday);
    expect(result.conflicts.expand((c) => c.ids).toSet(), {'fern'});
  });

  test('grouping can be turned off', () {
    final result = plan([
      item('b', IntervalRule(2, 4, 6), ago: 3),
      item('c', IntervalRule(2, 4, 6), ago: 2),
    ], const PlanPreferences(isGrouped: false));
    expect(result.rounds.map((r) => r.day), [
      monday + 1,
      monday + 2,
      monday + 5,
      monday + 6,
    ]);
    expect(
      result.rounds.expand((r) => r.care).map((c) => c.reason),
      everyElement(PlanReason.usualDay),
    );
  });

  test('rooms come in walking order', () {
    final result = plan([
      item('1', IntervalRule(1, 2, 3), ago: 3, room: 'kitchen'),
      item('2', IntervalRule(1, 2, 3), ago: 3, room: 'balcony'),
      item('3', IntervalRule(1, 2, 3), ago: 3, room: 'attic'),
    ], const PlanPreferences(roomOrder: ['balcony', 'kitchen']));
    expect(result.rounds.first.care.map((c) => c.room), [
      'balcony',
      'kitchen',
      'attic',
    ]);
  });

  test('fertiliser joins a watering and never causes one', () {
    final water = item('water', IntervalRule(4, 5, 6), ago: 1);
    final result = plan([
      water,
      item('feed', IntervalRule(25, 30, 35), ago: 60, within: 'water'),
    ]);
    expect(result.rounds.first.day, plan([water]).rounds.first.day);
    final first = result.rounds.first.care;
    expect(first.map((c) => c.id), ['feed', 'water']);
    expect(first.first.reason, PlanReason.withWatering);
    expect(
      result.rounds.expand((r) => r.care).where((c) => c.id == 'feed'),
      hasLength(1),
    );
  });

  test('fertiliser that is not due yet waits', () {
    final result = plan([
      item('water', IntervalRule(4, 5, 6), ago: 5),
      item('feed', IntervalRule(25, 30, 35), ago: 5, within: 'water'),
    ]);
    expect(
      result.rounds.expand((r) => r.care).map((c) => c.id),
      isNot(contains('feed')),
    );
  });

  test('an answer about fertiliser stays in the round of today', () {
    final result = plan([
      item('water', IntervalRule(4, 5, 6), ago: 6),
      item(
        'feed',
        IntervalRule(25, 30, 35),
        ago: 30,
        within: 'water',
        now: CareState(since: monday, last: monday),
      ),
    ]);
    final feed = result.rounds.first.care.firstWhere((c) => c.id == 'feed');
    expect((feed.day, feed.isAnswered), (monday, true));
  });

  test('the same id twice is refused', () {
    final one = item('a', IntervalRule(1, 2, 3));
    expect(() => plan([one, one]), throwsArgumentError);
  });

  test('wet soil keeps the plant in the round and plans the next check', () {
    final result = plan([
      item(
        'fern',
        IntervalRule(4, 5, 6),
        ago: 6,
        now: CareState(since: monday, last: monday + -6, notBefore: monday + 2),
      ),
    ]);
    expect(result.rounds.first.care.single.isAnswered, isTrue);
    expect(result.rounds[1].day, monday + 2);
    expect(result.rounds[1].care.single.reason, PlanReason.askedFor);
  });

  test('answering, one by one, never changes the round of today', () {
    final random = Random(5);
    for (var home = 0; home < 150; home++) {
      final items = randomHome(random, 12);
      final before = plan(items);
      final today = [
        for (final round in before.rounds)
          if (round.day == monday)
            for (final care in round.care) care.id,
      ];
      final answered = <String>{};
      for (final id in [...today]..shuffle(random)) {
        answered.add(id);
        final after = plan([
          for (final one in items)
            if (answered.contains(one.id))
              CareItem(
                id: one.id,
                rule: one.rule,
                room: one.room,
                morning: one.morning,
                now: CareState(since: monday, last: monday),
              )
            else
              one,
        ]);
        expect(after.rounds.first.day, monday);
        expect(after.rounds.first.care.map((c) => c.id), today);
        expect(
          after.rounds.first.care.where((c) => c.isAnswered).map((c) => c.id),
          unorderedEquals(answered),
        );
      }
    }
  });
}

List<CareItem> randomHome(Random random, int count) => [
  for (var i = 0; i < count; i++)
    () {
      final ideal = 1 + random.nextInt(20);
      final min = 1 + random.nextInt(ideal);
      final rule = switch (random.nextInt(4)) {
        0 => WeekdayRule({1 + random.nextInt(7), 1 + random.nextInt(7)}),
        1 => IntervalRule(min, ideal, ideal + random.nextInt(8)),
        _ => CheckRule(
          Dryness.values[random.nextInt(4)],
          days: 1 + random.nextDouble() * 20,
        ),
      };
      return item(
        'plant$i',
        rule,
        ago: random.nextInt(ideal + 4),
        room: 'room${random.nextInt(5)}',
      );
    }(),
];
