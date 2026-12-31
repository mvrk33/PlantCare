import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plantcare/ui/theme.dart';

void main() {
  double contrast(Color a, Color b) {
    final light = a.computeLuminance() + 0.05;
    final dark = b.computeLuminance() + 0.05;
    return light > dark ? light / dark : dark / light;
  }

  for (final (name, c) in [
    ('light', PlantColours.light),
    ('dark', PlantColours.dark),
  ]) {
    test('every text colour is readable in $name', () {
      for (final front in [c.text, c.quietText, c.leaf, c.water, c.problem]) {
        expect(contrast(front, c.page), greaterThan(4.5));
        expect(contrast(front, c.card), greaterThan(4.5));
      }
      expect(contrast(c.onLeaf, c.leaf), greaterThan(4.5));
      expect(contrast(c.text, c.chosen), greaterThan(4.5));
      expect(contrast(c.quietText, c.soft), greaterThan(4.5));
      expect(contrast(c.quietText, c.chosen), greaterThan(4.5));
      expect(contrast(c.onLeaf, c.plus), greaterThan(3));
      expect(contrast(Colors.white, c.hero), greaterThan(4.5));
      expect(contrast(Colors.white, c.heroLow), greaterThan(4.5));
    });
  }
}
