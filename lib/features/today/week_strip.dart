import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_planner.dart';
import '../../domain/garden.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// Today and the six days after it, with their rounds.
class WeekStrip extends StatelessWidget {
  const WeekStrip(this.view, {super.key});

  final TodayView view;

  @override
  Widget build(BuildContext context) {
    final byDay = {for (final round in view.plan.rounds) round.day: round};
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = 6.0;
          final least = 42.0 * textScaleOf(context).clamp(1, 1.5);
          final width = ((box.maxWidth - 2 * Shapes.side - 6 * gap) / 7).clamp(
            least,
            72.0,
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(Shapes.side, 0, Shapes.side, 18),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Padding(
                    padding: EdgeInsets.only(right: i < 6 ? gap : 0),
                    child: _Day(
                      width: width,
                      day: view.today + i,
                      round: byDay[view.today + i],
                      view: view,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.width,
    required this.day,
    required this.round,
    required this.view,
  });

  final double width;
  final CalendarDay day;
  final CareRound? round;
  final TodayView view;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final plants = _plants();
    final isToday = day == view.today;
    final isFull = plants.isNotEmpty;
    final front = isFull ? Colors.white : c.text;
    final what = isFull
        ? count(plants.length, 'plant', 'plants')
        : 'nothing planned';
    return Semantics(
      button: isFull,
      label: '${dayWords(day, view.today)}, $what',
      excludeSemantics: true,
      onTap: isFull ? () => _open(context, plants) : null,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: isFull ? null : c.edge,
        ),
        // The ring around today stands outside of its colour.
        foregroundDecoration: isToday
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.text, width: 2),
              )
            : null,
        child: Material(
          color: isFull ? c.hero : c.card,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isFull ? () => _open(context, plants) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                children: [
                  Text(
                    shortWeekday(day.weekday),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isFull ? front : c.quietText,
                    ),
                  ),
                  Text(
                    '${day.dayOfMonth}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: front,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 26,
                    child: isFull
                        ? const Picture('droplet', size: 24)
                        : Icon(Icons.circle, size: 5, color: c.quietText),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Plant> _plants() => {
    for (final care in round?.care ?? const <PlannedCare>[])
      if (view.garden.care(care.id) case (final plant, _)) plant,
  }.toList();

  void _open(BuildContext context, List<Plant> plants) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useRootNavigator: true,
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(
              24,
              0,
              24,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Text(
                '${dayWords(day, view.today)}, '
                '${count(plants.length, 'plant', 'plants')}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              for (final plant in plants)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      PlantPicture(
                        name: plant.name,
                        picture: Pictures.of(plant),
                        size: 44,
                        radius: 14,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          plant.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}
