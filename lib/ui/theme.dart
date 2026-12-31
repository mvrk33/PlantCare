import 'package:material_ui/material_ui.dart';

/// The colours of the app. `test/theme_test.dart` checks that words on them
/// can be read.
final class PlantColours {
  const PlantColours._({
    required this.page,
    required this.card,
    required this.soft,
    required this.line,
    required this.text,
    required this.quietText,
    required this.leaf,
    required this.onLeaf,
    required this.chosen,
    required this.plus,
    required this.hero,
    required this.heroLow,
    required this.water,
    required this.problem,
    required this.tints,
  });

  static const light = PlantColours._(
    page: Color(0xFFF6F4EA),
    card: Color(0xFFFFFFFF),
    soft: Color(0xFFF0EFE3),
    line: Color(0xFFE7E5D8),
    text: Color(0xFF17211B),
    quietText: Color(0xFF5C655E),
    leaf: Color(0xFF23693F),
    onLeaf: Color(0xFFFFFFFF),
    chosen: Color(0xFFDDEFDF),
    plus: Color(0xFF2E8B57),
    hero: Color(0xFF1F6B45),
    heroLow: Color(0xFF164F33),
    water: Color(0xFF1F6A94),
    problem: Color(0xFFA93A2B),
    tints: [
      Color(0xFFDDEEDC),
      Color(0xFFDCEBF3),
      Color(0xFFF6E7D3),
      Color(0xFFF4DFE4),
      Color(0xFFE9E3F3),
    ],
  );

  static const dark = PlantColours._(
    page: Color(0xFF111713),
    card: Color(0xFF1B231E),
    soft: Color(0xFF26302A),
    line: Color(0xFF2F3A33),
    text: Color(0xFFF0F4EF),
    quietText: Color(0xFFAAB6AD),
    leaf: Color(0xFF8CCBA2),
    onLeaf: Color(0xFF0F2417),
    chosen: Color(0xFF24402F),
    plus: Color(0xFF8CCBA2),
    hero: Color(0xFF1C5A3B),
    heroLow: Color(0xFF123F29),
    water: Color(0xFF8CC7EA),
    problem: Color(0xFFF2A093),
    tints: [
      Color(0xFF26402E),
      Color(0xFF223A47),
      Color(0xFF443725),
      Color(0xFF452F36),
      Color(0xFF383148),
    ],
  );

  static PlantColours of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light ? light : dark;

  final Color page;
  final Color card;

  /// Inside a card.
  final Color soft;
  final Color line;
  final Color text;
  final Color quietText;

  /// What can be pressed or is chosen.
  final Color leaf;
  final Color onLeaf;
  final Color chosen;
  final Color plus;

  /// The large picture and its hill, with white words on both.
  final Color hero;
  final Color heroLow;

  /// Only ever means water.
  final Color water;

  /// Only ever means a problem, never that somebody is late.
  final Color problem;

  /// Behind the pictures of plants.
  final List<Color> tints;

  /// The solid soft edge under everything that lies on the page.
  List<BoxShadow> get edge => this == dark
      ? const []
      : [BoxShadow(color: line, offset: const Offset(0, 5))];
}

abstract final class Shapes {
  static const card = 20.0;
  static const button = 16.0;
  static const side = 16.0;
}

ThemeData plantTheme(Brightness brightness) {
  final c = brightness == Brightness.light
      ? PlantColours.light
      : PlantColours.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: PlantColours.light.leaf,
        brightness: brightness,
      ).copyWith(
        primary: c.leaf,
        onPrimary: c.onLeaf,
        primaryContainer: c.chosen,
        onPrimaryContainer: c.text,
        secondaryContainer: c.chosen,
        onSecondaryContainer: c.text,
        surface: c.card,
        onSurface: c.text,
        onSurfaceVariant: c.quietText,
        surfaceContainerLowest: c.card,
        surfaceContainerLow: c.card,
        surfaceContainer: c.card,
        surfaceContainerHigh: c.card,
        surfaceContainerHighest: c.soft,
        outline: c.quietText,
        outlineVariant: c.line,
        error: c.problem,
      );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Poppins',
    scaffoldBackgroundColor: c.page,
  );
  TextStyle style(double size, FontWeight weight, {double height = 1.35}) =>
      TextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: 0,
        color: c.text,
      );
  final button = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Shapes.button),
  );
  final buttonText = style(14, FontWeight.w600);
  OutlineInputBorder field(Color colour, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Shapes.button),
    borderSide: BorderSide(color: colour, width: width),
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: style(68, FontWeight.w700, height: 1),
      headlineMedium: style(23, FontWeight.w700, height: 1.2),
      titleLarge: style(17.5, FontWeight.w700),
      titleMedium: style(15.5, FontWeight.w700),
      titleSmall: style(14.5, FontWeight.w600),
      bodyLarge: style(15, FontWeight.w400),
      bodyMedium: style(14, FontWeight.w400, height: 1.4),
      bodySmall: style(12.5, FontWeight.w400).copyWith(color: c.quietText),
      labelLarge: buttonText,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: button,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        side: BorderSide(color: c.line, width: 1.5),
        shape: button,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: button,
        textStyle: buttonText,
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: style(14.5, FontWeight.w500),
      subtitleTextStyle: style(
        12.5,
        FontWeight.w400,
      ).copyWith(color: c.quietText),
      iconColor: c.quietText,
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: style(15, FontWeight.w400).copyWith(color: c.quietText),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: field(c.quietText, 1),
      focusedBorder: field(c.text, 2),
      border: field(c.quietText, 1),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      titleTextStyle: style(20, FontWeight.w700),
      contentTextStyle: style(15, FontWeight.w400, height: 1.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Shapes.card),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.card,
      textStyle: style(15, FontWeight.w500),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Shapes.button),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: button,
      insetPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      contentTextStyle: style(
        14.5,
        FontWeight.w500,
      ).copyWith(color: scheme.onInverseSurface),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
  );
}
