import 'package:material_ui/material_ui.dart';

import '../domain/calendar_day.dart';
import '../domain/species.dart';
import 'parts.dart';
import 'theme.dart';
import 'words.dart';

typedef CareFact = ({IconData icon, String name, String value});

/// Short facts, two in a row.
class FactGrid extends StatelessWidget {
  const FactGrid(this.facts, {super.key});

  final List<CareFact> facts;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (final fact in facts)
            SizedBox(
              // Large words need the whole width.
              width: textScaleOf(context) <= 1.3
                  ? (box.maxWidth - 8) / 2
                  : box.maxWidth,
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      fact.icon,
                      size: 20,
                      color: fact.icon == Icons.water_drop_outlined
                          ? c.water
                          : c.leaf,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fact.name, style: text.bodySmall),
                          Text(
                            fact.value,
                            style: text.bodySmall!.copyWith(
                              color: c.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One sentence with a sign before it.
class CareNote extends StatelessWidget {
  const CareNote(this.icon, this.words, {this.title, this.colour, super.key});

  final IconData icon;
  final String words;
  final String? title;
  final Color? colour;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final style = Theme.of(context).textTheme.bodySmall!
        .copyWith(color: c.text);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colour ?? c.leaf),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (title != null)
                    TextSpan(
                      text: '$title  ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  TextSpan(text: words),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

/// Which water it takes.
CareFact waterFactOf(Species one) => (
  icon: Icons.opacity_outlined,
  name: 'Water quality',
  value: waterNeedWords(one.waterNeeds),
);

/// What this kind of plant likes, without water.
List<CareFact> factsOf(
  Species one, {
  bool isWithFeed = true,
  bool includeLight = true,
}) => [
  if (one.light case final light? when includeLight)
    (icon: Icons.wb_sunny_outlined, name: 'Light', value: light.title),
  if (one.places.isNotEmpty)
    (
      icon: Icons.place_outlined,
      name: 'Good places',
      value: one.places.map((place) => place.title).join(', '),
    ),
  if (one.heightCm case final height?)
    (icon: Icons.height, name: 'Grows up to', value: sizeWords(height)),
  if (one.feedEveryWeeks case final weeks? when isWithFeed)
    (
      icon: Icons.eco_outlined,
      name: 'Fertiliser',
      value: weeks == 1 ? 'Every week' : 'Every $weeks weeks',
    ),
  if (one.lowestTemperature case final lowest?)
    (icon: Icons.ac_unit, name: 'Not colder than', value: '$lowest °C'),
];

/// Dangers, and a hint for the season.
List<Widget> notesOf(BuildContext context, Species one, CalendarDay today) => [
  if (one.hasWarning)
    CareNote(
      Icons.warning_amber_rounded,
      one.dangerNote ?? 'Some parts are poisonous.',
      colour: PlantColours.of(context).problem,
    ),
  // The monsoon, in most of India.
  if (today.month >= 6 && today.month <= 9 && one.monsoon != null)
    CareNote(Icons.umbrella_outlined, one.monsoon!)
  else if (one.tip != null)
    CareNote(Icons.lightbulb_outline, one.tip!),
];
