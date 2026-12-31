import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/garden.dart';
import '../../domain/species.dart';
import '../../state/species.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';

/// Ways to look through the guide.
enum _Filter {
  indoor('Indoors'),
  balcony('Balcony'),
  terrace('Terrace'),
  garden('Garden'),
  hanging('Hanging'),
  water('In water'),
  shade('Little light'),
  flowers('Flowers'),
  kitchen('Kitchen'),
  fruit('Fruit and trees'),
  india('From India');

  const _Filter(this.title);

  final String title;

  bool fits(Species one) => switch (this) {
    indoor => one.places.contains(PlantPlace.indoor),
    balcony => one.places.contains(PlantPlace.balcony),
    terrace => one.places.contains(PlantPlace.terrace),
    garden => one.places.contains(PlantPlace.garden),
    hanging => one.growsIn.contains(GrowsIn.hanging),
    water => one.growsIn.contains(GrowsIn.water),
    shade => [one.light, ...one.lightTolerated].contains(LightLevel.low),
    flowers => one.category == 'flower',
    kitchen => const {'herb', 'vegetable'}.contains(one.category),
    fruit => const {'fruit', 'tree', 'palm'}.contains(one.category),
    india => one.isFromIndia ?? false,
  };
}

class GuideScreen extends ConsumerStatefulWidget {
  const GuideScreen({super.key});

  @override
  ConsumerState<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends ConsumerState<GuideScreen> {
  final _search = TextEditingController();
  _Filter? _filter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(speciesProvider);
    final language = ref.watch(nameLanguageProvider).value;
    final filter = _filter;
    final found = [
      for (final one
          in library.value?.search(_search.text) ?? const <Species>[])
        if (filter == null || filter.fits(one)) one,
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView.builder(
          padding: EdgeInsets.only(
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: found.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) return _head(library, language);
            if (index == found.length + 1) {
              return library.isLoading
                  ? const SizedBox()
                  : found.isEmpty
                  ? const EmptyPage(
                      picture: 'seedling',
                      title: 'Not in the guide yet',
                      text:
                          'You can still add it to your plants. A name is '
                          'enough.',
                    )
                  : const SizedBox();
            }
            return _SpeciesRow(species: found[index - 1], language: language);
          },
        ),
      ),
    );
  }

  Widget _head(AsyncValue<SpeciesLibrary> library, NameLanguage? language) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopRow(
            title: 'Plant guide',
            actions: [_Language(language: language)],
          ),
          if (library.hasError)
            const SoftCard(child: Text('The guide could not be opened.')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _search,
              autocorrect: false,
              decoration: InputDecoration(
                filled: true,
                fillColor: PlantColours.of(context).card,
                prefixIcon: const Icon(Icons.search),
                hintText: 'Tulsi, துளசி, holy basil …',
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                for (final filter in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Pill(
                      text: filter.title,
                      isChosen: _filter == filter,
                      onTap: () => setState(
                        () => _filter = _filter == filter ? null : filter,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _Language extends ConsumerWidget {
  const _Language({required this.language});

  final NameLanguage? language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PlantColours.of(context);
    return PopupMenuButton<NameLanguage>(
      tooltip: 'Names in another language',
      initialValue: language,
      onSelected: ref.read(nameLanguageProvider.notifier).choose,
      itemBuilder: (_) => [
        for (final one in NameLanguage.values)
          PopupMenuItem(value: one, child: Text('${one.own}  ${one.title}')),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(24),
          boxShadow: c.edge,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate, size: 18, color: c.text),
            const SizedBox(width: 6),
            Text(
              language?.own ?? '',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeciesRow extends StatelessWidget {
  const _SpeciesRow({required this.species, required this.language});

  final Species species;
  final NameLanguage? language;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final local = species.nameIn(language);
    return SoftCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push('/guide/${species.id}'),
      child: Row(
        children: [
          PlantPicture(
            name: species.name,
            picture: species.picture,
            example: species.photo?.asset,
            size: 68,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(species.name, style: text.titleSmall),
                if (local != null) Text('${local.script}  ${local.latin}'),
                Text(
                  species.scientificName,
                  style: text.bodySmall!.copyWith(fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          if (species.hasWarning)
            Icon(
              Icons.warning_amber_rounded,
              color: PlantColours.of(context).problem,
              semanticLabel: 'Poisonous parts',
            ),
        ],
      ),
    );
  }
}
