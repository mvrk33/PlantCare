import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/garden.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// The picture at the top, up to the edge of the screen, with one number.
class TodayHero extends StatelessWidget {
  const TodayHero(this.view, {super.key});

  final TodayView view;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final words = _words(view);
    final asked = view.asked.length;
    final done = asked - view.open.length;
    final isLarge = textScaleOf(context) > 1.4;
    TextStyle white(double size, FontWeight weight) => TextStyle(
      fontFamily: 'Poppins',
      fontSize: size,
      fontWeight: weight,
      height: 1.25,
      color: Colors.white,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CustomPaint(
        painter: GardenPainter(c.hero, c.heroLow),
        child: Stack(
          children: [
            // Where words are large, they need the room.
            if (!isLarge) const Positioned.fill(child: _Scene()),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.paddingOf(context).top + 18,
                24,
                // The page below lies over the end of the picture.
                28 + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Today', style: white(26, FontWeight.w700)),
                  ),
                  SizedBox(height: words.number == null ? 10 : 4),
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (words.number != null)
                          MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Text(
                              '${words.number}',
                              style: white(
                                60,
                                FontWeight.w700,
                              ).copyWith(height: 1.05, letterSpacing: -2),
                            ),
                          )
                        else
                          const SizedBox(height: 28),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isLarge ? double.infinity : 210,
                          ),
                          child: Text(
                            words.about,
                            style: words.number == null
                                ? white(26, FontWeight.w700)
                                : white(17, FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: words.number == null ? 32 : 12),
                  Text(longDay(view.today), style: white(20, FontWeight.w700)),
                  if (words.next != null)
                    Text(words.next!, style: white(15, FontWeight.w400)),
                  if (asked > 1 && done > 0) ...[
                    const SizedBox(height: 14),
                    _Progress(done: done, all: asked),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({int? number, String about, String? next}) _words(TodayView view) {
  if (!view.garden.plants.any((plant) => plant.status == PlantStatus.alive)) {
    return (number: null, about: 'Your garden begins here', next: null);
  }
  final open = view.open.length;
  final next = view.next.firstOrNull;
  final nextWords = next == null
      ? null
      : 'Then ${count(next.care.length, 'plant', 'plants')} '
            '${dayAfter(next.day, view.today)}';
  if (open > 0) {
    return (
      number: open,
      about: open == 1 ? 'plant to look after' : 'plants to look after',
      next: nextWords,
    );
  }
  if (next == null) {
    return (number: null, about: 'All fine for the next week', next: null);
  }
  final days = next.day.since(view.today);
  return (
    number: days,
    about: days == 1 ? 'day until the next round' : 'days until the next round',
    next: 'All plants are fine until ${dayInside(next.day, view.today)}',
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.all});

  final int done;
  final int all;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$done of $all done',
    child: Row(
      children: [
        for (var i = 0; i < all; i++)
          Flexible(
            child: Container(
              height: 7,
              constraints: const BoxConstraints(maxWidth: 44),
              margin: EdgeInsets.only(right: all > 20 ? 1 : 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: i < done ? 1 : 0.3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Plants on the hill, under a sun.
class _Scene extends StatelessWidget {
  const _Scene();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final h = box.maxHeight;
      final w = box.maxWidth;
      final pot = (w * 0.36).clamp(96.0, 170.0).clamp(0.0, h * 0.42);
      Widget at(
        String name,
        double size, {
        required double right,
        required double foot,
      }) => Positioned(
        right: right,
        top: foot - size,
        child: Picture(name, size: size),
      );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          at('sun', 46, right: w * 0.34, foot: h * 0.33),
          at('cloud', 54, right: 20, foot: h * 0.30),
          at('butterfly', 30, right: w * 0.40, foot: h * 0.50),
          at('herb', pot * 0.42, right: pot * 0.98, foot: h * 0.71),
          at('potted_plant', pot, right: 14, foot: h * 0.79),
        ],
      );
    },
  );
}
