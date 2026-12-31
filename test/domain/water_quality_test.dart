import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/water_quality.dart';

void main() {
  const mango = WaterNeeds(salt: SaltTolerance.sensitive);
  const tulsi = WaterNeeds(salt: SaltTolerance.medium);
  const guava = WaterNeeds(salt: SaltTolerance.tolerant);
  const spider = WaterNeeds(
    avoid: {WaterTrouble.fluoride, WaterTrouble.chlorine},
  );
  const nobodyKnows = WaterNeeds();

  WaterFit bore(WaterNeeds needs, [int? tds]) =>
      fitOf(needs, HomeWater(WaterKind.bore, tds: tds));
  WaterFit tap(WaterNeeds needs, [int? tds]) =>
      fitOf(needs, HomeWater(WaterKind.tap, tds: tds));

  test('salt counts by what was measured', () {
    expect(bore(mango, 450), WaterFit.fine);
    expect(bore(mango, 451), WaterFit.purer);
    expect(bore(tulsi, 1000), WaterFit.fine);
    expect(bore(tulsi, 1200), WaterFit.purer);
    expect(bore(guava, 1900), WaterFit.fine);
    expect(bore(guava, 3500), WaterFit.purer);
    expect(tap(mango, 700), WaterFit.purer);
  });

  test('bore water that was never measured counts as rather salty', () {
    expect(bore(mango), WaterFit.purer);
    expect(bore(tulsi), WaterFit.fine);
    expect(bore(nobodyKnows), WaterFit.unsure);
    expect(tap(mango), WaterFit.fine);
    expect(tap(nobodyKnows), WaterFit.fine);
  });

  test('what nobody knows is not called fine with much salt', () {
    expect(bore(nobodyKnows, 400), WaterFit.fine);
    expect(bore(nobodyKnows, 900), WaterFit.unsure);
  });

  test('fluoride stays in the water, chlorine goes', () {
    expect(tap(spider), WaterFit.purer);
    expect(bore(spider, 100), WaterFit.purer);
    expect(
      tap(const WaterNeeds(avoid: {WaterTrouble.chlorine})),
      WaterFit.letStand,
    );
    expect(
      bore(const WaterNeeds(avoid: {WaterTrouble.chlorine}), 100),
      WaterFit.fine,
    );
  });

  test('rain and RO water suit all', () {
    for (final needs in [mango, guava, spider, nobodyKnows]) {
      expect(fitOf(needs, const HomeWater(WaterKind.pure)), WaterFit.fine);
    }
  });
}
