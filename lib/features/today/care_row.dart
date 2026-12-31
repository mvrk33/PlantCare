import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_history.dart';
import '../../domain/care_planner.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';
import '../../domain/water_quality.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../state/water.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// Fertiliser that is planned with this watering and not answered yet.
bool hasOpenFeed(TodayView view, String plantId) {
  final id = Plant.careId(plantId, CareKind.feed);
  return [
    ...view.plan.daily,
    ...?view.round?.care,
  ].any((care) => care.id == id && !care.isAnswered);
}

Future<void> _record(
  BuildContext context,
  WidgetRef ref,
  List<NewEvent> events,
  String text,
) async {
  final store = ref.read(storeProvider);
  final messenger = ScaffoldMessenger.of(context);
  var ids = <String>[];
  final isSaved = await tryTo(messenger, () async {
    ids = await store.record(events);
  });
  if (!isSaved || !context.mounted) return;
  say(context, text, onUndo: () => tryTo(messenger, () => store.undo(ids)));
}

/// Without a word about the soil, so nothing is learned from it.
Future<void> waterAll(
  BuildContext context,
  WidgetRef ref,
  TodayView view,
  List<PlannedCare> cares,
) => _record(context, ref, [
  for (final care in cares)
    if (view.garden.care(care.id) case (final plant, _)) ...[
      (
        plantId: plant.id,
        care: CareKind.water,
        event: CareEvent.done(view.today),
      ),
      if (hasOpenFeed(view, plant.id))
        (
          plantId: plant.id,
          care: CareKind.feed,
          event: CareEvent.done(view.today),
        ),
    ],
], '${count(cares.length, 'plant', 'plants')} watered');

enum _More { veryDry, earlier, tomorrow, otherDay, skip }

/// One plant of the round, with its reason and its answers.
class CareRow extends ConsumerStatefulWidget {
  const CareRow({required this.care, required this.view, super.key});

  final PlannedCare care;
  final TodayView view;

  @override
  ConsumerState<CareRow> createState() => _CareRowState();
}

class _CareRowState extends ConsumerState<CareRow> {
  var _withFeed = true;
  var _isBusy = false;

  Future<void> _answer(Plant plant, CareEvent event, String text) async {
    // A second tap would water twice.
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final feed =
        _withFeed &&
        event.action == CareAction.done &&
        hasOpenFeed(widget.view, plant.id);
    await _record(context, ref, [
      (plantId: plant.id, care: CareKind.water, event: event),
      if (feed)
        (
          plantId: plant.id,
          care: CareKind.feed,
          event: CareEvent.done(event.day),
        ),
    ], text);
    if (mounted) setState(() => _isBusy = false);
  }

  Future<void> _more(Plant plant, _More choice) async {
    final today = widget.view.today;
    final date = DateTime(today.year, today.month, today.dayOfMonth);
    switch (choice) {
      case _More.veryDry:
        await _answer(
          plant,
          CareEvent.done(today, soil: Soil.veryDry),
          '${plant.name} watered. The next check comes sooner.',
        );
      case _More.tomorrow:
        await _answer(
          plant,
          CareEvent.postponed(today, today + 1),
          '${plant.name} moved to tomorrow',
        );
      case _More.skip:
        await _answer(plant, CareEvent.skipped(today), '${plant.name} skipped');
      case _More.earlier:
        final picked = await showDatePicker(
          context: context,
          helpText: 'When was it watered?',
          initialDate: date.subtract(const Duration(days: 1)),
          firstDate: DateTime(date.year - 1, date.month, date.day),
          lastDate: date.subtract(const Duration(days: 1)),
        );
        if (picked == null || !mounted) return;
        final day = CalendarDay.of(picked);
        await _answer(
          plant,
          CareEvent.done(day),
          '${plant.name} counts from ${dayInside(day, today)}',
        );
      case _More.otherDay:
        final picked = await showDatePicker(
          context: context,
          helpText: 'Move to which day?',
          initialDate: date.add(const Duration(days: 1)),
          firstDate: date.add(const Duration(days: 1)),
          lastDate: date.add(const Duration(days: 60)),
        );
        if (picked == null || !mounted) return;
        final day = CalendarDay.of(picked);
        await _answer(
          plant,
          CareEvent.postponed(today, day),
          day > widget.care.window.latest
              ? '${plant.name} moved to ${dayInside(day, today)}. That is '
                    'later than it usually waits.'
              : '${plant.name} moved to ${dayInside(day, today)}',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final care = widget.care;
    final found = view.garden.care(care.id);
    if (found == null) return const SizedBox();
    final (plant, _) = found;
    final rule = plant.currentRule(CareKind.water)!;
    final colours = PlantColours.of(context);
    final today = view.today;

    final cover = plant.cover;
    final picture = PlantPicture(
      name: plant.name,
      picture: Pictures.of(plant),
      photo: cover == null
          ? null
          : ref.watch(photoFilesProvider).pathOf(cover.thumbnail),
      example: ref.watch(examplePhotoProvider(plant.scientificName)),
    );
    final text = Theme.of(context).textTheme;
    final home = ref.watch(homeWaterProvider).value;
    final needs = ref.watch(speciesProvider).value?.of(plant)?.waterNeeds;
    final isPurer =
        !care.isAnswered &&
        home != null &&
        needs != null &&
        fitOf(needs, home) == WaterFit.purer;
    Widget head(String about, {Widget? trailing}) => Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(Shapes.button),
            onTap: () => context.push('/plant/${plant.id}'),
            child: Row(
              children: [
                picture,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(plant.name, style: text.titleSmall),
                      Text(about, style: text.bodySmall),
                      if (isPurer)
                        Text(
                          'Rain or RO water',
                          style: text.bodySmall!.copyWith(
                            color: colours.water,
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
        ?trailing,
      ],
    );

    if (care.isAnswered) {
      final last = plant.history.lastWhere(
        (entry) => entry.care == CareKind.water && entry.event.day == today,
      );
      return Padding(
        padding: const EdgeInsets.all(12),
        child: head(
          eventWords(last, today, plant.growsIn),
          trailing: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(
              Icons.check_circle,
              color: colours.leaf,
              size: 30,
              semanticLabel: 'Done',
            ),
          ),
        ),
      );
    }

    final isCheck = rule is CheckRule;
    final answers = [
      if (isCheck)
        OutlinedButton(
          onPressed: _isBusy
              ? null
              : () => _answer(
                  plant,
                  CareEvent.stillMoist(today),
                  '${plant.name} needs no water yet',
                ),
          child: const Text('Still moist'),
        ),
      FilledButton(
        onPressed: _isBusy
            ? null
            : () => _answer(
                plant,
                CareEvent.done(today, soil: isCheck ? Soil.dry : null),
                plant.growsIn == GrowsIn.water
                    ? '${plant.name} has fresh water'
                    : '${plant.name} watered',
              ),
        child: Text(
          isCheck
              ? 'Dry, watered'
              : plant.growsIn == GrowsIn.water
              ? 'Fresh water given'
              : 'Watered',
        ),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head(
            reasonWords(care, rule, today),
            trailing: PopupMenuButton<_More>(
              tooltip: 'More for ${plant.name}',
              enabled: !_isBusy,
              onSelected: (choice) => _more(plant, choice),
              itemBuilder: (_) => [
                for (final (choice, words) in [
                  if (isCheck) (_More.veryDry, 'Was very dry, watered'),
                  (_More.earlier, 'Watered on an earlier day'),
                  (_More.tomorrow, 'Move to tomorrow'),
                  (_More.otherDay, 'Move to another day'),
                  (_More.skip, 'Skip this time'),
                ])
                  PopupMenuItem(value: choice, child: Text(words)),
              ],
            ),
          ),
          if (hasOpenFeed(view, plant.id))
            CheckboxListTile(
              value: _withFeed,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Add fertiliser to the water'),
              onChanged: (value) => setState(() => _withFeed = value ?? false),
            ),
          const SizedBox(height: 10),
          if (textScaleOf(context) > 1.25)
            for (final answer in answers)
              Padding(padding: const EdgeInsets.only(bottom: 6), child: answer)
          else
            Row(
              children: [
                for (final (index, answer) in answers.indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(child: answer),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
