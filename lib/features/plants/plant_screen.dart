import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_history.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';
import '../../domain/milestone.dart';
import '../../domain/species.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../state/water.dart';
import '../../ui/care_facts.dart';
import '../../ui/growth_card.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';
import 'pick_photo.dart';

enum _Menu { givenAway, dead, alive, delete }

class PlantScreen extends ConsumerStatefulWidget {
  const PlantScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<PlantScreen> createState() => _PlantScreenState();
}

class _PlantScreenState extends ConsumerState<PlantScreen> {
  var _isBusy = false;
  var _isAllShown = false;
  var _allMilestones = false;

  Future<void> _recordMilestone(Plant plant, CalendarDay today) async {
    final kind = await showDialog<MilestoneKind>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('What happened?'),
        children: [
          for (final kind in MilestoneKind.values)
            ListTile(
              title: Text(kind.label),
              onTap: () => Navigator.pop(context, kind),
            ),
        ],
      ),
    );
    if (kind == null || !mounted) return;
    final now = DateTime(today.year, today.month, today.dayOfMonth);
    final day = await showDatePicker(
      context: context,
      helpText: kind.label,
      initialDate: now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (day == null || !mounted) return;
    final store = ref.read(storeProvider);
    var added = false;
    final saved = await _change(() async {
      added = await store.addMilestone(
        plant.id,
        Milestone(CalendarDay.of(day), kind),
      );
    });
    if (saved && mounted) {
      say(
        context,
        added
            ? '${kind.label} saved in Notes'
            : 'Already recorded for this day',
      );
    }
  }

  /// One change at a time.
  Future<bool> _change(Future<void> Function() change) async {
    if (_isBusy) return false;
    setState(() => _isBusy = true);
    final isDone = await tryTo(ScaffoldMessenger.of(context), change);
    if (mounted) setState(() => _isBusy = false);
    return isDone;
  }

  Future<void> _answer(Plant plant, CareEvent event, String words) async {
    final store = ref.read(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    var ids = <String>[];
    final isDone = await _change(() async {
      ids = await store.record([
        (plantId: plant.id, care: CareKind.water, event: event),
      ]);
    });
    if (!isDone || !mounted) return;
    say(context, words, onUndo: () => tryTo(messenger, () => store.undo(ids)));
  }

  Future<void> _addPhoto(Plant plant) async {
    final source = await pickPhoto(context);
    if (source == null || !mounted) return;
    final store = ref.read(storeProvider);
    final files = ref.read(photoFilesProvider);
    final today = ref.read(todayProvider);
    await _change(() async {
      final photo = await files.import(source, today);
      await store.addPhoto(plant.id, photo);
    });
  }

  Future<void> _menu(Plant plant, _Menu choice) async {
    final store = ref.read(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    switch (choice) {
      case _Menu.givenAway:
        await _change(() => store.setStatus(plant.id, PlantStatus.givenAway));
      case _Menu.dead:
        await _change(() => store.setStatus(plant.id, PlantStatus.dead));
      case _Menu.alive:
        await _change(() => store.setStatus(plant.id, PlantStatus.alive));
      case _Menu.delete:
        final isSure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete ${plant.name}?'),
            content: const Text(
              'Its photos and history go too. To keep them, mark it as dead or '
              'given away instead.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (isSure != true) return;
        if (!await _change(() => store.removePlant(plant.id)) || !mounted) {
          return;
        }
        say(
          context,
          '${plant.name} deleted',
          onUndo: () => tryTo(messenger, () => store.restorePlant(plant.id)),
        );
        context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(todayViewProvider).value;
    final plant = view?.garden.plant(widget.id);
    if (view == null || plant == null) {
      return const Scaffold(
        body: SafeArea(
          child: Align(alignment: Alignment.topCenter, child: TopRow()),
        ),
      );
    }
    final isAlive = plant.status == PlantStatus.alive;
    final files = ref.watch(photoFilesProvider);
    final store = ref.watch(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    final today = view.today;
    final text = Theme.of(context).textTheme;
    final species = ref.watch(speciesProvider).value?.of(plant);
    final milestones = <Milestone>[];
    final otherNotes = <String>[];
    for (final line in plant.notes.split('\n')) {
      final entry = Milestone.parse(line);
      if (entry == null) {
        otherNotes.add(line);
      } else {
        milestones.add(entry);
      }
    }
    milestones.sort((a, b) => b.day.compareTo(a.day));
    final notes = otherNotes.join('\n').trim();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            TopRow(
              actions: [
                RoundButton(
                  tooltip: 'Change',
                  icon: Icons.edit_outlined,
                  onPressed: () => context.push('/plant/${plant.id}/edit'),
                ),
                RoundMenu<_Menu>(
                  tooltip: 'More',
                  onSelected: (choice) => _menu(plant, choice),
                  items: [
                    if (isAlive) ...[
                      (_Menu.givenAway, 'Given away'),
                      (_Menu.dead, 'It died'),
                    ] else
                      (_Menu.alive, 'It is here again'),
                    (_Menu.delete, 'Delete'),
                  ],
                ),
              ],
            ),
            _PlantHero(
              plant: plant,
              view: view,
              photo: plant.cover == null
                  ? null
                  : files.pathOf(plant.cover!.file),
              example: species?.photo?.asset,
            ),
            if (isAlive) _careCard(plant, view, species),
            if (species != null) _AboutSpecies(species, today),
            GrowthCard(species, today),
            TitledCard(
              title: 'Milestones',
              children: [
                if (milestones.isEmpty)
                  const Text(
                    'Keep a timeline of new leaves, flowers, harvests and more.',
                  )
                else ...[
                  for (final entry in milestones.take(
                    _allMilestones ? milestones.length : 3,
                  ))
                    CareNote(
                      Icons.eco_outlined,
                      dayWords(entry.day, today),
                      title: entry.kind.label,
                    ),
                  if (milestones.length > 3)
                    TextButton(
                      onPressed: () =>
                          setState(() => _allMilestones = !_allMilestones),
                      child: Text(
                        _allMilestones
                            ? 'Show less'
                            : 'All milestones (${milestones.length})',
                      ),
                    ),
                  TextButton(
                    onPressed: () => context.push('/plant/${plant.id}/edit'),
                    child: const Text('Edit or remove in Notes'),
                  ),
                ],
                if (isAlive)
                  OutlinedButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () => _recordMilestone(plant, today),
                    icon: const Icon(Icons.add),
                    label: const Text('Record milestone'),
                  ),
              ],
            ),
            TitledCard(
              title: 'Photos',
              trailing: TextButton.icon(
                onPressed: _isBusy ? null : () => _addPhoto(plant),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add'),
              ),
              children: [
                if (plant.photos.isEmpty)
                  const Text('One photo now and then shows how it grows.')
                else
                  SizedBox(
                    height: 104,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: plant.photos.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final photo = plant.photos[index];
                        return Semantics(
                          button: true,
                          label:
                              'Photo from ${dayInside(photo.takenOn, today)}',
                          child: GestureDetector(
                            onTap: () => _showPhoto(plant, photo),
                            child: PlantPicture(
                              name: plant.name,
                              picture: Pictures.of(plant),
                              size: 104,
                              photo: files.pathOf(photo.thumbnail),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
            if (notes.isNotEmpty || plant.acquiredOn != null)
              TitledCard(
                title: 'Notes',
                children: [
                  if (notes.isNotEmpty) Text(notes),
                  if (plant.acquiredOn case final day?)
                    Text(
                      'With you since ${dayInside(day, today)}.',
                      style: text.bodySmall,
                    ),
                ],
              ),
            TitledCard(
              title: 'History',
              children: [
                if (plant.history.isEmpty)
                  const Text('What you do will appear here.'),
                for (final (index, entry)
                    in plant.history.reversed
                        .take(_isAllShown ? 200 : 4)
                        .indexed) ...[
                  if (index > 0) const Divider(),
                  Row(
                    children: [
                      Picture(
                        entry.care == CareKind.feed
                            ? 'lotion_bottle'
                            : 'droplet',
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(eventWords(entry, today, plant.growsIn)),
                              Text(
                                dayWords(entry.event.day, today),
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove this entry',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () async {
                          final isGone = await tryTo(
                            messenger,
                            () => store.undo([entry.id]),
                          );
                          if (!isGone || !context.mounted) return;
                          say(
                            context,
                            'Entry removed',
                            onUndo: () =>
                                tryTo(messenger, () => store.redo([entry.id])),
                          );
                        },
                      ),
                    ],
                  ),
                ],
                if (plant.history.length > 4)
                  TextButton(
                    onPressed: () => setState(() => _isAllShown = !_isAllShown),
                    child: Text(
                      _isAllShown
                          ? 'Show less'
                          : 'Show all ${plant.history.length}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// When it was watered and fed, and when again.
  Widget _careCard(Plant plant, TodayView view, Species? species) {
    final c = PlantColours.of(context);
    final today = view.today;
    final water = plant.currentRule(CareKind.water);
    final last = plant.lastDone(CareKind.water);
    final next = view.nextWater(plant);
    final fed = plant.lastDone(CareKind.feed);
    final isInWater = plant.growsIn == GrowsIn.water;
    final isCheck = water is CheckRule && !isInWater;
    final feedDay = plant.nextFeed;
    final advised = species?.feedEveryWeeks;
    return TitledCard(
      title: 'Care',
      children: [
        FactGrid([
          (
            icon: Icons.water_drop_outlined,
            name: isInWater ? 'Last fresh water' : 'Last watered',
            value: last == null ? 'Not yet' : _ago(last, today),
          ),
          (
            icon: Icons.event_outlined,
            name: isInWater
                ? 'Next fresh water'
                : isCheck
                ? 'Next soil check'
                : 'Next watering',
            value: next == null ? 'Not planned' : dayWords(next, today),
          ),
          if (water != null)
            (icon: Icons.repeat, name: 'Rhythm', value: ruleWords(water)),
          (
            icon: Icons.eco_outlined,
            name: 'Fertiliser',
            value: feedDay == null
                ? advised == null
                      ? 'Not planned'
                      : 'Not planned. Advised: every '
                            '${advised == 1 ? 'week' : '$advised weeks'}'
                : [
                    if (fed != null) 'Last ${dayInside(fed, today)}',
                    if (feedDay.since(next ?? today) <= 0)
                      'With the next water'
                    else
                      'Next ${dayInside(feedDay, today)}',
                  ].join('. '),
          ),
        ]),
        if (isCheck)
          CareNote(
            Icons.touch_app_outlined,
            '${water.dryness.advice}.',
            colour: c.water,
          ),
        if (species != null)
          CareNote(
            Icons.opacity_outlined,
            waterAdvice(species.waterNeeds, ref.watch(homeWaterProvider).value),
            title: 'Water quality:',
            colour: c.water,
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (isCheck && next == today) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: _isBusy
                      ? null
                      : () => _answer(
                          plant,
                          CareEvent.stillMoist(today),
                          '${plant.name} needs no water yet',
                        ),
                  child: const Text('Still moist'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: FilledButton(
                onPressed: _isBusy
                    ? null
                    : () => _answer(
                        plant,
                        CareEvent.done(today),
                        '${plant.name} watered',
                      ),
                child: Text(isInWater ? 'Fresh water now' : 'Watered now'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// "Yesterday" or "12 March, 5 days ago".
  static String _ago(CalendarDay day, CalendarDay today) {
    final days = today.since(day);
    return days < 2
        ? dayWords(day, today)
        : '$days days ago, ${dayWords(day, today)}';
  }

  Future<void> _showPhoto(Plant plant, PlantPhoto photo) async {
    final files = ref.read(photoFilesProvider);
    final store = ref.read(storeProvider);
    final today = ref.read(todayProvider);
    final messenger = ScaffoldMessenger.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(dayWords(photo.takenOn, today)),
            actions: [
              IconButton(
                tooltip: 'Use as main photo',
                icon: const Icon(Icons.star_outline),
                onPressed: () {
                  tryTo(messenger, () => store.setCover(plant.id, photo.id));
                  Navigator.pop(context);
                },
              ),
              IconButton(
                tooltip: 'Delete photo',
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  tryTo(messenger, () => store.removePhoto(photo.id));
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          body: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.file(
                File(files.pathOf(photo.file)),
                semanticLabel: 'Photo of ${plant.name}',
                errorBuilder: (_, _, _) => const Text('This photo is missing'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The plant, its name, and the days until its next check.
class _PlantHero extends StatelessWidget {
  const _PlantHero({
    required this.plant,
    required this.view,
    required this.photo,
    required this.example,
  });

  final Plant plant;
  final TodayView view;
  final String? photo;

  /// A photo of the same kind of plant, without an own one.
  final String? example;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo != null || example != null;
    final c = PlantColours.of(context);
    final next = view.nextWater(plant);
    final days = next?.since(view.today);
    final isLarge = textScaleOf(context) > 1.4;
    final isCheck =
        plant.growsIn != GrowsIn.water &&
        plant.currentRule(CareKind.water) is CheckRule;
    final place = switch (plant.status) {
      PlantStatus.alive => [
        view.garden.space(plant.spaceId)?.name ?? 'No space yet',
        plant.growsIn.title,
      ].join(' · '),
      PlantStatus.givenAway => 'Given away',
      PlantStatus.dead => 'Died. Its history stays here.',
    };
    TextStyle white(double size, FontWeight weight) => TextStyle(
      fontFamily: 'Poppins',
      fontSize: size,
      fontWeight: weight,
      height: 1.25,
      color: Colors.white,
    );
    final words = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (days != null)
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (days > 0)
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: Text(
                        '$days',
                        style: white(
                          56,
                          FontWeight.w700,
                        ).copyWith(height: 1.05),
                      ),
                    ),
                  Text(
                    days == 0
                        ? isCheck
                              ? 'Check the soil today'
                              : 'Water today'
                        : '${days == 1 ? 'day' : 'days'} to the next '
                              '${isCheck ? 'soil check' : 'water'}',
                    style: days == 0
                        ? white(22, FontWeight.w700)
                        : white(16, FontWeight.w600),
                  ),
                ],
              ),
            ),
          SizedBox(height: hasPhoto ? 44 : 20),
          Semantics(
            header: true,
            child: Text(plant.name, style: white(21, FontWeight.w700)),
          ),
          if (plant.scientificName != null)
            Text(
              plant.scientificName!,
              style: white(
                14.5,
                FontWeight.w400,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
          Text(place, style: white(14.5, FontWeight.w400)),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Shapes.card),
        boxShadow: c.edge,
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: GardenPainter(c.hero, c.heroLow),
        child: Stack(
          children: [
            if (hasPhoto) ...[
              Positioned.fill(
                child: photo == null
                    ? Image.asset(
                        example!,
                        fit: BoxFit.cover,
                        semanticLabel:
                            'Example photo of the same kind of plant',
                        errorBuilder: (_, _, _) => const SizedBox(),
                      )
                    : Image.file(
                        File(photo!),
                        fit: BoxFit.cover,
                        cacheWidth: 1200,
                        semanticLabel: 'Photo of ${plant.name}',
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
              ),
              // Words must be readable on any photo.
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, 0.45, 1],
                      colors: [
                        Color(0x99000000),
                        Color(0x59000000),
                        Color(0xCC000000),
                      ],
                    ),
                  ),
                ),
              ),
              if (photo == null)
                const Positioned(right: 14, top: 14, child: ExampleMark()),
            ] else if (!isLarge)
              Positioned(
                right: 14,
                top: 0,
                bottom: 36,
                child: Center(child: Picture(Pictures.of(plant), size: 112)),
              ),
            SizedBox(width: double.infinity, child: words),
          ],
        ),
      ),
    );
  }
}

/// The most important things about this kind of plant. The rest is a tap away.
class _AboutSpecies extends ConsumerWidget {
  const _AboutSpecies(this.species, this.today);

  final Species species;
  final CalendarDay today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(plantNamesProvider).value ?? const PlantNames();
    final water = PlantColours.of(context).water;
    return TitledCard(
      title: 'What ${names.of(species)} likes',
      children: [
        FactGrid([
          waterFactOf(species),
          ...factsOf(species, isWithFeed: false),
        ]),
        ...notesOf(context, species, today),
        if (species.tooLittleWater case final sign?)
          CareNote(
            Icons.water_drop_outlined,
            sign,
            title: 'Thirsty?',
            colour: water,
          ),
        if (species.tooMuchWater case final sign?)
          CareNote(
            Icons.water_damage_outlined,
            sign,
            title: 'Too wet?',
            colour: water,
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.push('/guide/${species.id}'),
          icon: const Icon(Icons.menu_book_outlined, size: 20),
          label: const Text('Full care guide'),
        ),
      ],
    );
  }
}
