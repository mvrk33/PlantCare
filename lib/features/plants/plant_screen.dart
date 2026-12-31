import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/care_history.dart';
import '../../domain/garden.dart';
import '../../domain/species.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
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

  /// One change at a time.
  Future<bool> _change(Future<void> Function() change) async {
    if (_isBusy) return false;
    setState(() => _isBusy = true);
    final isDone = await tryTo(ScaffoldMessenger.of(context), change);
    if (mounted) setState(() => _isBusy = false);
    return isDone;
  }

  Future<void> _water(Plant plant) async {
    final store = ref.read(storeProvider);
    final today = ref.read(todayProvider);
    final messenger = ScaffoldMessenger.of(context);
    var ids = <String>[];
    final isDone = await _change(() async {
      ids = await store.record([
        (plantId: plant.id, care: CareKind.water, event: CareEvent.done(today)),
      ]);
    });
    if (!isDone || !mounted) return;
    say(
      context,
      '${plant.name} watered',
      onUndo: () => tryTo(messenger, () => store.undo(ids)),
    );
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
    final water = plant.currentRule(CareKind.water);
    final feed = plant.currentRule(CareKind.feed);
    final last = plant.lastDone(CareKind.water);
    final species = ref.watch(speciesProvider).value?.of(plant);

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
            if (isAlive)
              TitledCard(
                title: 'Water',
                children: [
                  Text(
                    water == null
                        ? 'No watering planned.'
                        : '${ruleWords(water)}.',
                  ),
                  if (last != null)
                    Text('Last watered ${dayAfter(last, today)}.'),
                  if (feed != null)
                    Text(
                      'Fertiliser ${ruleWords(feed).toLowerCase()}, with the '
                      'water.',
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _isBusy ? null : () => _water(plant),
                    child: Text(
                      plant.growsIn == GrowsIn.water
                          ? 'Fresh water now'
                          : 'Watered now',
                    ),
                  ),
                ],
              ),
            if (species != null) _AboutSpecies(species),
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
            if (plant.notes.isNotEmpty || plant.acquiredOn != null)
              TitledCard(
                title: 'Notes',
                children: [
                  if (plant.notes.isNotEmpty) Text(plant.notes),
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
                    in plant.history.reversed.take(50).indexed) ...[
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
              ],
            ),
          ],
        ),
      ),
    );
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
      padding: const EdgeInsets.all(22),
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
                          72,
                          FontWeight.w700,
                        ).copyWith(height: 1.05),
                      ),
                    ),
                  Text(
                    days == 0
                        ? 'Look today'
                        : days == 1
                        ? 'day to the next look'
                        : 'days to the next look',
                    style: days == 0
                        ? white(28, FontWeight.w700)
                        : white(16, FontWeight.w600),
                  ),
                ],
              ),
            ),
          SizedBox(height: hasPhoto ? 70 : 26),
          Semantics(
            header: true,
            child: Text(plant.name, style: white(24, FontWeight.w700)),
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
                child: Center(child: Picture(Pictures.of(plant), size: 136)),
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
  const _AboutSpecies(this.species);

  final Species species;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(plantNamesProvider).value ?? const PlantNames();
    final c = PlantColours.of(context);
    final text = Theme.of(context).textTheme;
    Widget row(IconData icon, String words, {Color? colour}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colour ?? c.quietText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(words, style: TextStyle(color: colour)),
          ),
        ],
      ),
    );
    return SoftCard(
      onTap: () => context.push('/guide/${species.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'About ${names.of(species)}',
                  style: text.titleMedium,
                ),
              ),
              Icon(Icons.chevron_right, color: c.quietText),
            ],
          ),
          const SizedBox(height: 6),
          if (species.light case final light?)
            row(Icons.wb_sunny_outlined, light.title),
          row(
            Icons.water_drop_outlined,
            'Water again: ${species.dryness.title.toLowerCase()}',
          ),
          if (species.hasWarning)
            row(
              Icons.warning_amber_rounded,
              species.dangerNote ?? 'Some parts are poisonous.',
              colour: c.problem,
            ),
        ],
      ),
    );
  }
}
