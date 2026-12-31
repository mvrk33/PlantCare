import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plantcare/app/app.dart';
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
      for (final front in [
        c.text,
        c.quietText,
        c.leaf,
        c.water,
        c.soon,
        c.problem,
      ]) {
        expect(contrast(front, c.page), greaterThan(4.5));
        expect(contrast(front, c.card), greaterThan(4.5));
      }
      expect(contrast(c.onLeaf, c.leaf), greaterThan(4.5));
    });
  }

  testWidgets('the app starts, also dark, small and with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const PlantCareApp());
    expect(find.text('PlantCare'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
