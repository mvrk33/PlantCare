import 'package:material_ui/material_ui.dart';

import '../domain/calendar_day.dart';
import '../domain/species.dart';
import 'care_facts.dart';
import 'parts.dart';
import 'theme.dart';
import 'words.dart';

class GrowthCard extends StatelessWidget {
  const GrowthCard(this.species, this.today, {super.key});

  final Species? species;
  final CalendarDay today;

  @override
  Widget build(BuildContext context) {
    final one = species;
    final flowers = one?.floweringMonths ?? const <int>[];
    final fruit = one?.fruitingMonths ?? const <int>[];
    final small = Theme.of(context).textTheme.bodySmall;
    final speed = one?.growthSpeed;
    return TitledCard(
      title: 'Growth & seasons',
      children: [
        if (one == null)
          const Text(
            'No guide match yet. You can still track milestones below.',
          )
        else ...[
          FactGrid([
            (
              icon: Icons.trending_up,
              name: 'Growth speed',
              value: speed == null
                  ? 'Not known'
                  : '${speed[0].toUpperCase()}${speed.substring(1)}',
            ),
            (
              icon: Icons.height,
              name: 'Mature height',
              value: one.heightCm == null
                  ? 'Not known'
                  : 'Up to ${sizeWords(one.heightCm!)}',
            ),
            if (one.widthCm case final width?)
              (
                icon: Icons.swap_horiz,
                name: 'Mature width',
                value: 'Up to ${sizeWords(width)}',
              ),
          ]),
          CareNote(
            Icons.schedule,
            one.lifespan ?? 'Not known',
            title: 'Lifespan',
          ),
          for (final (label, months) in [
            ('Flowers', flowers),
            ('Fruit', fruit),
          ]) ...[
            const SizedBox(height: 12),
            Text(
              '$label: ${months.isEmpty ? 'No season recorded' : monthsWords(months)}',
            ),
            if (months.isNotEmpty) _MonthStrip(months, today.month),
          ],
          const SizedBox(height: 8),
          Text(
            flowers.isEmpty && fruit.isEmpty
                ? 'Missing dates do not mean this plant never flowers or fruits.'
                : 'The outline marks this month. Seasons vary by climate and variety. Fruit may not be ready to harvest.',
            style: small,
          ),
        ],
      ],
    );
  }
}

class _MonthStrip extends StatelessWidget {
  const _MonthStrip(this.months, this.current);

  final List<int> months;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    // The full month ranges above stay readable at any text size.
    return ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Row(
          children: [
            for (var m = 1; m <= 12; m++)
              Expanded(
                child: Container(
                  alignment: Alignment.center,
                  margin: const EdgeInsets.fromLTRB(1, 5, 1, 0),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: months.contains(m) ? c.chosen : c.soft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: m == current ? c.text : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'JFMAMJJASOND'[m - 1],
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Icon(
                        months.contains(m) ? Icons.check : Icons.remove,
                        size: 13,
                        color: months.contains(m) ? c.leaf : c.quietText,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
