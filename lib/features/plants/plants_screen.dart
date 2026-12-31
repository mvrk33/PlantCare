import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/garden.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

class PlantsScreen extends ConsumerStatefulWidget {
  const PlantsScreen({super.key});

  @override
  ConsumerState<PlantsScreen> createState() => _PlantsScreenState();
}

class _PlantsScreenState extends ConsumerState<PlantsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: switch (ref.watch(todayViewProvider)) {
        AsyncData(:final value) => _list(value),
        AsyncError(:final error) => ProblemPage(
          error: error,
          onRetry: () => ref.invalidate(gardenProvider),
        ),
        _ => const SizedBox(),
      },
    ),
  );

  Widget _list(TodayView view) {
    final garden = view.garden;
    if (garden.plants.isEmpty) {
      return EmptyPage(
        picture: Pictures.pot,
        title: 'No plants yet',
        text: 'Add your first plant. A name is enough.',
        action: Column(
          children: [
            FilledButton.icon(
              onPressed: () => context.push('/plant/new'),
              icon: const Icon(Icons.add),
              label: const Text('Add a plant'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.push('/guide'),
              child: const Text('Look in the plant guide'),
            ),
          ],
        ),
      );
    }
    final words = _search.text.trim().toLowerCase();
    bool fits(Plant plant) =>
        words.isEmpty ||
        plant.name.toLowerCase().contains(words) ||
        (plant.scientificName?.toLowerCase().contains(words) ?? false) ||
        (garden.space(plant.spaceId)?.name.toLowerCase().contains(words) ??
            false);
    final groups = <(String, List<Plant>)>[
      for (final id in [for (final space in garden.spaces) space.id, null])
        (
          garden.space(id)?.name ?? 'No space yet',
          [
            for (final plant in garden.plants)
              if (plant.status == PlantStatus.alive &&
                  plant.spaceId == id &&
                  fits(plant))
                plant,
          ],
        ),
      (
        'Past plants',
        [
          for (final plant in garden.plants)
            if (plant.status != PlantStatus.alive && fits(plant)) plant,
        ],
      ),
    ];
    final width = MediaQuery.sizeOf(context).width;
    final columns = (width / (180 * textScaleOf(context))).floor().clamp(1, 5);
    // A title, or the plants that stand side by side.
    final rows = <Object>[
      for (final (title, plants) in groups)
        if (plants.isNotEmpty) ...[
          title,
          for (var i = 0; i < plants.length; i += columns)
            plants.skip(i).take(columns).toList(),
        ],
    ];
    return ListView.builder(
      padding: EdgeInsets.only(bottom: roomBelow(context)),
      itemCount: rows.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Row(
            children: [
              const Expanded(child: PageTitle('Plants')),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: RoundButton(
                  icon: Icons.menu_book_outlined,
                  tooltip: 'Plant guide',
                  onPressed: () => context.push('/guide'),
                ),
              ),
            ],
          );
        }
        if (index == 1) return _searchField(words);
        return switch (rows[index - 2]) {
          final List<Plant> plants => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 17),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: i < plants.length
                          ? _PlantCard(plant: plants[i], view: view)
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          final Object title => SectionTitle('$title'),
        };
      },
    );
  }

  Widget _searchField(String words) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: TextField(
      controller: _search,
      decoration: InputDecoration(
        filled: true,
        fillColor: PlantColours.of(context).card,
        prefixIcon: const Icon(Icons.search),
        hintText: 'Search',
        suffixIcon: words.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_search.clear),
              ),
      ),
      onChanged: (_) => setState(() {}),
    ),
  );
}

class _PlantCard extends ConsumerWidget {
  const _PlantCard({required this.plant, required this.view});

  final Plant plant;
  final TodayView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PlantColours.of(context);
    final text = Theme.of(context).textTheme;
    final cover = plant.cover;
    final next = view.nextWater(plant);
    final isDue = next == view.today;
    final corners = BorderRadius.circular(Shapes.card);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: corners, boxShadow: c.edge),
      child: Material(
        color: c.card,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/plant/${plant.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 116,
                child: PlantPicture(
                  name: plant.name,
                  picture: Pictures.of(plant),
                  size: null,
                  radius: 0,
                  photo: cover == null
                      ? null
                      : ref.watch(photoFilesProvider).pathOf(cover.thumbnail),
                  example: ref.watch(
                    examplePhotoProvider(plant.scientificName),
                  ),
                  isMarked: true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plant.name, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (next != null) ...[
                          Icon(Icons.water_drop, size: 16, color: c.water),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            switch (plant.status) {
                              PlantStatus.givenAway => 'Given away',
                              PlantStatus.dead => 'Died',
                              PlantStatus.alive when next == null =>
                                'No watering',
                              PlantStatus.alive => dayWords(next!, view.today),
                            },
                            style: text.bodySmall!.copyWith(
                              color: isDue ? c.water : null,
                              fontWeight: isDue ? FontWeight.w700 : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
