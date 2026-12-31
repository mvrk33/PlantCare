import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_history.dart';
import 'package:plantcare/domain/care_planner.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';

void main() {
  final today = CalendarDay(2027, 1, 20);
  Plant fern(List<CareEvent> events, {CareRule? rule, PlantStatus? status}) =>
      Plant(
        id: 'fern',
        name: 'Fern',
        status: status ?? PlantStatus.alive,
        rules: {
          CareKind.water: PlantRule(
            rule: rule ?? CheckRule(Dryness.surface, startDays: 5),
            startsOn: today + -60,
          ),
        },
        history: [
          for (final (index, event) in events.indexed)
            HistoryEntry(id: '$index', care: CareKind.water, event: event),
        ],
      );
  CarePlan plan(Plant plant) => Garden(
    spaces: const [],
    plants: [plant],
  ).plan(today, const PlanPreferences());

  test('a lesson learned today does not take the plant out of the round', () {
    // Found moist and then dry a day later: the rhythm gets longer, so far
    // that this morning it would not have been due at all.
    final before = [CareEvent.done(today + -4)];
    expect(plan(fern(before)).rounds.first.day, today + 1);
    final due = [CareEvent.done(today + -5)];
    expect(plan(fern(due)).rounds.first.day, today);
    for (final answer in [
      CareEvent.done(today, soil: Soil.dry),
      CareEvent.done(today, soil: Soil.veryDry),
      CareEvent.stillMoist(today),
      CareEvent.postponed(today, today + 9),
      CareEvent.skipped(today),
    ]) {
      final after = plan(fern([...due, answer]));
      expect(after.rounds.first.day, today, reason: '${answer.action}');
      expect(after.rounds.first.care.single.isAnswered, isTrue);
      expect(after.rounds.skip(1).every((round) => round.day > today), isTrue);
    }
  });

  test('water given for an earlier day moves the plan', () {
    final late = fern([CareEvent.done(today + -9), CareEvent.done(today + -1)]);
    expect(plan(late).rounds.first.day > today, isTrue);
  });

  test('plants that are gone need nothing', () {
    for (final status in [PlantStatus.dead, PlantStatus.givenAway]) {
      expect(plan(fern([], status: status)).rounds, isEmpty);
    }
  });

  test('a hanging plant is looked at sooner, one in the ground later', () {
    for (final dryness in Dryness.values) {
      int first(GrowsIn growsIn) =>
          growsIn.firstRule(dryness).after(today).ideal.since(today);
      expect(first(GrowsIn.hanging), lessThan(first(GrowsIn.pot)));
      expect(first(GrowsIn.ground), greaterThan(first(GrowsIn.pot)));
      expect(first(GrowsIn.pot), dryness.firstCheck);
    }
  });

  test('finds the plant behind an id', () {
    final garden = Garden(spaces: const [], plants: [fern([])]);
    expect(garden.care('fern/water')?.$2, CareKind.water);
    expect(garden.care('gone/water'), isNull);
  });
}
