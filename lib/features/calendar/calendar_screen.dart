import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../domain/garden.dart';
import '../../domain/outlook.dart';
import '../../state/outlook.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// What was done, what is planned, and what is likely after that.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// Months from the present one.
  var _offset = 0;
  CalendarDay? _chosen;

  @override
  Widget build(BuildContext context) {
    final garden = ref.watch(gardenProvider).value;
    final today = ref.watch(todayProvider);
    final ahead = ref.watch(outlookProvider).value ?? const {};
    if (garden == null) {
      return const Scaffold(
        body: SafeArea(child: TopRow(title: 'Calendar')),
      );
    }
    final past = <CalendarDay, List<(Plant, HistoryEntry)>>{};
    var first = today;
    for (final plant in garden.plants) {
      for (final entry in plant.history) {
        (past[entry.event.day] ??= []).add((plant, entry));
        if (entry.event.day < first) first = entry.event.day;
      }
    }
    final month = CalendarDay(today.year, today.month + _offset, 1);
    final days = CalendarDay(month.year, month.month + 1, 1).since(month);
    final chosen = _chosen ?? today;
    final text = Theme.of(context).textTheme;

    void go(int by) => setState(() {
      _offset += by;
      _chosen = _offset == 0
          ? today
          : CalendarDay(today.year, today.month + _offset, 1);
    });

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const TopRow(title: 'Calendar'),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Month before',
                        icon: const Icon(Icons.chevron_left),
                        onPressed: first < month ? () => go(-1) : null,
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            monthWords(month),
                            textAlign: TextAlign.center,
                            style: text.titleMedium,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _offset < 2 ? () => go(1) : null,
                      ),
                    ],
                  ),
                  ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var day = 1; day <= 7; day++)
                          Expanded(
                            child: Text(
                              shortWeekday(day),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: text.bodySmall!.copyWith(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (var row = 1 - month.weekday; row < days; row += 7)
                    Row(
                      children: [
                        for (var i = row; i < row + 7; i++)
                          Expanded(
                            child: i < 0 || i >= days
                                ? const SizedBox()
                                : _DayCell(
                                    day: month + i,
                                    today: today,
                                    isChosen: month + i == chosen,
                                    done: past[month + i]?.length ?? 0,
                                    planned: ahead[month + i],
                                    onTap: () =>
                                        setState(() => _chosen = month + i),
                                  ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  const _Legend(),
                ],
              ),
            ),
            _DayCard(
              day: chosen,
              today: today,
              garden: garden,
              done: past[chosen] ?? const [],
              planned: ahead[chosen],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.today,
    required this.isChosen,
    required this.done,
    required this.planned,
    required this.onTap,
  });

  final CalendarDay day;
  final CalendarDay today;
  final bool isChosen;
  final int done;
  final OutlookDay? planned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final planned = this.planned;
    final isSure = planned != null && !planned.isEstimate;
    final about = [
      if (done > 0) count(done, 'entry', 'entries'),
      if (planned != null)
        '${count(planned.ids.length, 'plant', 'plants')} '
            '${isSure ? 'planned' : 'expected'}',
    ];
    final (ground, front) = isSure
        ? (c.hero, Colors.white)
        : planned != null || done > 0
        ? (c.chosen, c.text)
        : (Colors.transparent, day < today ? c.quietText : c.text);
    return Semantics(
      button: true,
      selected: isChosen,
      label: [
        dayWords(day, today),
        if (about.isEmpty) 'nothing' else ...about,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: ground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: isChosen
                ? BorderSide(color: c.text, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: SizedBox(
                height: 48,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${day.dayOfMonth}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.2,
                        color: front,
                        fontWeight: day == today
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    SizedBox(
                      height: 14,
                      child: done > 0
                          ? Icon(Icons.check, size: 13, color: front)
                          : planned != null
                          ? Icon(
                              isSure
                                  ? Icons.water_drop
                                  : Icons.water_drop_outlined,
                              size: 12,
                              color: front,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The signs, so that colour is never the only one.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 14,
        children: [
          for (final (icon, words) in const [
            (Icons.check, 'Done'),
            (Icons.water_drop, 'Planned'),
            (Icons.water_drop_outlined, 'Likely'),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: c.leaf),
                const SizedBox(width: 4),
                Text(words, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.today,
    required this.garden,
    required this.done,
    required this.planned,
  });

  final CalendarDay day;
  final CalendarDay today;
  final Garden garden;
  final List<(Plant, HistoryEntry)> done;
  final OutlookDay? planned;

  @override
  Widget build(BuildContext context) {
    final planned = this.planned;
    final done = this.done;
    // Today's answers are told as what was done.
    final answered = {for (final (plant, _) in done) plant.id};
    final plants = [
      for (final id in planned?.ids ?? const <String>[])
        if (garden.care(id) case (final plant, _)
            when day != today || !answered.contains(plant.id))
          plant,
    ];
    Widget row(Plant plant, String about) => InkWell(
      onTap: () => context.push('/plant/${plant.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            PlantPicture(
              name: plant.name,
              picture: Pictures.of(plant),
              size: 40,
              radius: 13,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plant.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(about, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return TitledCard(
      title: dayWords(day, today),
      children: [
        for (final (plant, entry) in done)
          row(plant, eventWords(entry, today, plant.growsIn)),
        for (final plant in plants)
          row(plant, garden.space(plant.spaceId)?.name ?? 'No space yet'),
        if (done.isEmpty && plants.isEmpty)
          Text(day < today ? 'Nothing was entered.' : 'Nothing is planned.'),
        if (planned?.isEstimate ?? false) ...[
          const SizedBox(height: 6),
          Text(
            'Likely, if every round before is done in time. The soil decides.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
