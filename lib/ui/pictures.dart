import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../domain/garden.dart';
import 'theme.dart';

/// Names of the files in `assets/pictures`.
abstract final class Pictures {
  static const pot = 'potted_plant';

  /// The beginnings of words in the name of a plant, English, Hindi and Tamil,
  /// and the picture that fits. The first match counts.
  static const _byWord = {
    'rose': ['rose', 'gulab', 'roja'],
    'tulip': ['tulip'],
    'lotus': ['lotus', 'lily', 'lilies', 'kamal'],
    'cherry_blossom': ['jasmin', 'mogra', 'malli', 'cherry', 'orchid'],
    'blossom': [
      'hibiscus',
      'gudhal',
      'marigold',
      'genda',
      'daisy',
      'sunflower',
      'chrysanth',
    ],
    'bouquet': ['bouquet', 'mixed', 'geranium', 'petunia'],
    'herb': [
      'tulsi',
      'basil',
      'mint',
      'pudina',
      'curry',
      'coriander',
      'parsley',
      'thyme',
      'oregano',
      'herb',
    ],
    'mango': ['mango'],
    'tangerine': ['orange', 'lemon', 'lime', 'nimbu', 'citrus', 'tangerine'],
    'red_apple': ['apple', 'pomegranate'],
    'palm_tree': ['palm', 'areca', 'banana', 'coconut'],
    'evergreen_tree': ['pine', 'cypress', 'araucaria'],
    'deciduous_tree': ['ficus', 'neem', 'bonsai', 'tree', 'banyan'],
    'seedling': ['seed', 'sprout', 'cutting', 'baby'],
  };

  static String of(Plant plant) =>
      forPlant(plant.name, plant.scientificName, plant.growsIn);

  static String forPlant(
    String name, [
    String? scientificName,
    GrowsIn growsIn = GrowsIn.pot,
  ]) {
    final words = '$name ${scientificName ?? ''}'.toLowerCase().split(
      RegExp(r'[^\p{L}]+', unicode: true),
    );
    for (final MapEntry(key: picture, value: starts) in _byWord.entries) {
      if (words.any((word) => starts.any(word.startsWith))) return picture;
    }
    return switch (growsIn) {
      GrowsIn.pot || GrowsIn.hanging => pot,
      GrowsIn.ground => 'deciduous_tree',
      GrowsIn.water => 'herb',
    };
  }
}

/// A picture that only decorates, so screen readers leave it out.
class Picture extends StatelessWidget {
  const Picture(this.name, {required this.size, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/pictures/$name.webp',
    width: size,
    height: size,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );
}

/// The photo of a plant, or a picture that fits its name.
class PlantPicture extends StatelessWidget {
  const PlantPicture({
    required this.name,
    required this.picture,
    this.photo,
    this.size = 56,
    this.radius = Shapes.button,
    super.key,
  });

  /// Gives the colour behind the picture.
  final String name;

  /// One of [Pictures], until there is a photo.
  final String picture;

  /// The path of a file.
  final String? photo;

  /// Null fills the room there is.
  final double? size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final tints = PlantColours.of(context).tints;
    final sum = name.codeUnits.fold(0, (sum, unit) => sum + unit);
    final drawn = ColoredBox(
      color: tints[sum % tints.length],
      child: LayoutBuilder(
        builder: (_, box) => Center(
          child: Picture(picture, size: box.biggest.shortestSide * 0.64),
        ),
      ),
    );
    // The name always stands beside it.
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: photo == null
              ? drawn
              : Image.file(
                  File(photo!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => drawn,
                ),
        ),
      ),
    );
  }
}

/// Fine lines, a hill, and perhaps a sun and clouds.
class GardenPainter extends CustomPainter {
  const GardenPainter(this.sky, this.hill, {this.hasHill = true});

  final Color sky;
  final Color hill;
  final bool hasHill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final w = size.width / 380;
    for (var y = -60.0; y < size.height + 60; y += 10) {
      canvas.drawPath(
        Path()
          ..moveTo(-20 * w, y + 60)
          ..cubicTo(80 * w, y + 10, 200 * w, y + 120, 400 * w, y + 30),
        line,
      );
    }
    if (!hasHill) return;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.70)
        ..cubicTo(
          size.width * 0.3,
          h * 0.58,
          size.width * 0.65,
          h * 0.66,
          size.width,
          h * 0.74,
        )
        ..lineTo(size.width, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = hill,
    );
  }

  @override
  bool shouldRepaint(GardenPainter old) =>
      old.sky != sky || old.hill != hill || old.hasHill != hasHill;
}
