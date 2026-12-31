import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/calendar_day.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/domain/outlook.dart';
import 'package:plantcare/domain/plant_voice.dart';

void main() {
  final monday = CalendarDay(2027, 1, 4);

  Garden garden(
    int plants,
    GrowsIn growsIn,
    CareRule rule, {
    bool hasRoom = true,
  }) => Garden(
    spaces: const [Space(id: 's', name: 'Balcony')],
    plants: [
      for (var i = 0; i < plants; i++)
        Plant(
          id: 'p$i',
          name: 'Plant$i',
          spaceId: hasRoom ? 's' : null,
          growsIn: growsIn,
          rules: {CareKind.water: PlantRule(rule: rule, startsOn: monday)},
        ),
    ],
  );

  PlantWords say(
    Garden garden,
    int day, {
    int waited = 0,
    bool isMorning = true,
  }) => plantWords(
    garden,
    OutlookDay(monday + day, [
      for (final plant in garden.plants) '${plant.id}/water',
    ], isEstimate: false),
    waitingSince: monday + (day - waited),
    isMorning: isMorning,
  );

  final homes = [
    for (final growsIn in GrowsIn.values)
      for (final rule in [CheckRule(Dryness.surface), IntervalRule(3, 3, 3)])
        for (final count in [1, 2, 3, 4, 9])
          for (final hasRoom in [true, false])
            garden(count, growsIn, rule, hasRoom: hasRoom),
  ];

  test('nothing is claimed, and nobody is blamed', () {
    final bad = RegExp(
      r'thirst|dying|die\b|dead|sad\b|cry|late\b|forgot|neglect|miss you|'
      r'disappoint|hurry|urgent|overdue|!!',
      caseSensitive: false,
    );
    for (final home in homes) {
      for (var day = 0; day < 60; day++) {
        for (final waited in [0, 1, 2, 9]) {
          final words = say(home, day, waited: waited, isMorning: day.isEven);
          final all = '${words.title} ${words.text}';
          expect(all, isNot(matches(bad)));
          // No picture alone on a line.
          expect(
            words.title,
            isNot(matches(RegExp(r' [\u2600-\u27BF\uD800-\uDFFF]'))),
          );
          expect(all, contains(words.plant.name));
          expect(words.title.length, lessThan(40), reason: words.title);
        }
      }
    }
  });

  test('the words change from day to day, and plants take turns', () {
    for (final home in homes) {
      for (final waited in [0, 5]) {
        final said = [
          for (var day = 0; day < 60; day++) say(home, day, waited: waited),
        ];
        for (var day = 2; day < 60; day++) {
          String line(int i) => said[i].title.replaceAll(RegExp(r'\d'), '');
          expect(line(day), isNot(line(day - 1)));
          expect(line(day), isNot(line(day - 2)));
        }
        expect({
          for (final words in said) words.plant.id,
        }, hasLength(home.plants.length));
      }
    }
  });

  test('soil is never spoken of where there is none', () {
    final home = garden(1, GrowsIn.water, IntervalRule(7, 7, 7));
    for (var day = 0; day < 30; day++) {
      final words = say(home, day, isMorning: false);
      expect('${words.title} ${words.text}', isNot(contains('soil')));
    }
  });

  test('others are named, but not all of many', () {
    final rule = CheckRule(Dryness.surface);
    expect(
      say(garden(2, GrowsIn.pot, rule), 0).text,
      endsWith('would like a visit, too.'),
    );
    expect(
      say(garden(9, GrowsIn.pot, rule), 0).text,
      contains('and 5 more would like a visit, too.'),
    );
  });
}
