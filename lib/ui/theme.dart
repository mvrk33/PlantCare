import 'package:material_ui/material_ui.dart';

/// The colours of docs/UI_UX_RESEARCH.md. `test/theme_test.dart` checks that
/// they stay readable.
final class PlantColours {
  const PlantColours._({
    required this.page,
    required this.card,
    required this.text,
    required this.quietText,
    required this.leaf,
    required this.onLeaf,
    required this.water,
    required this.soon,
    required this.problem,
  });

  static const light = PlantColours._(
    page: Color(0xFFF7F6F1),
    card: Color(0xFFFFFFFF),
    text: Color(0xFF1D2A22),
    quietText: Color(0xFF56635A),
    leaf: Color(0xFF2F6B47),
    onLeaf: Color(0xFFFFFFFF),
    water: Color(0xFF1F6A94),
    soon: Color(0xFF8A5A00),
    problem: Color(0xFFA93A2B),
  );

  static const dark = PlantColours._(
    page: Color(0xFF121A15),
    card: Color(0xFF1B2620),
    text: Color(0xFFE8EEE9),
    quietText: Color(0xFFA3B1A7),
    leaf: Color(0xFF8CCBA2),
    onLeaf: Color(0xFF0F2417),
    water: Color(0xFF8CC7EA),
    soon: Color(0xFFE9BC6A),
    problem: Color(0xFFF2A093),
  );

  final Color page;
  final Color card;
  final Color text;
  final Color quietText;
  final Color leaf;
  final Color onLeaf;

  /// Only ever means water.
  final Color water;
  final Color soon;

  /// Only ever means a problem, never that somebody is late.
  final Color problem;
}

ThemeData plantTheme(Brightness brightness) {
  final colours = brightness == Brightness.light
      ? PlantColours.light
      : PlantColours.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: PlantColours.light.leaf,
        brightness: brightness,
      ).copyWith(
        primary: colours.leaf,
        onPrimary: colours.onLeaf,
        surface: colours.page,
        onSurface: colours.text,
        onSurfaceVariant: colours.quietText,
        error: colours.problem,
      );
  return ThemeData(colorScheme: scheme, scaffoldBackgroundColor: colours.page);
}
