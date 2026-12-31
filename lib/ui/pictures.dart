import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

export '../domain/pictures.dart';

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
    this.example,
    this.isMarked = false,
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

  /// The asset of a photo of the same kind of plant, if there is no own one.
  final String? example;

  /// Whether it says that [example] is not the plant itself.
  final bool isMarked;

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
          child: photo != null
              ? Image.file(
                  File(photo!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => drawn,
                )
              : example != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      example!,
                      fit: BoxFit.cover,
                      // Small ones need little of it.
                      cacheWidth: size == null || size! > 120 ? 600 : 240,
                      errorBuilder: (_, _, _) => drawn,
                    ),
                    if (isMarked)
                      const Positioned(
                        left: 8,
                        bottom: 8,
                        child: ExampleMark(),
                      ),
                  ],
                )
              : drawn,
        ),
      ),
    );
  }
}

/// Says that a photo shows another plant of the same kind.
class ExampleMark extends StatelessWidget {
  const ExampleMark({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.62),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        'Example',
        style: TextStyle(fontSize: 11.5, color: Colors.white),
      ),
    ),
  );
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
