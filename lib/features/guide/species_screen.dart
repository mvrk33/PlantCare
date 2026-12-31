import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/species.dart';
import '../../state/species.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// Everything that is known about one kind of plant, and where it comes from.
class SpeciesScreen extends ConsumerWidget {
  const SpeciesScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final one = ref.watch(speciesProvider).value?.byId(id);
    final language = ref.watch(nameLanguageProvider).value;
    if (one == null) {
      return const Scaffold(
        body: SafeArea(
          child: Align(alignment: Alignment.topCenter, child: TopRow()),
        ),
      );
    }
    final local = one.nameIn(language);
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    Widget card(String title, List<(String, String?)> facts) {
      final known = [
        for (final (name, value) in facts)
          if (value != null && value.isNotEmpty) (name, value),
      ];
      return known.isEmpty
          ? const SizedBox()
          : TitledCard(
              title: title,
              children: [for (final (name, value) in known) _Fact(name, value)],
            );
    }

    final names = [
      for (final language in NameLanguage.values)
        if (one.localNames[language] case final names?)
          (
            language.title,
            names.map((name) => '${name.script} (${name.latin})').join(', '),
          ),
    ];
    final areUnchecked = one.localNames.values.any(
      (names) => names.any((name) => !name.isChecked),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const TopRow(),
            if (one.photo case final photo?)
              _Photo(photo: photo, name: one.name),
            _Hero(species: one, local: local),
            if (!one.isReviewed)
              SoftCard(
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: c.quietText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Collected from the sources below. A plant expert has '
                        'not checked it yet.',
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            TitledCard(title: 'About', children: [Text(one.description)]),
            TitledCard(
              title: 'Children and pets',
              children: [
                _Fact(
                  'People',
                  one.isFood && one.people == Danger.unknown
                      ? 'Grown as food. Eat only the usual parts'
                      : one.people.title,
                  isWarning: one.people.isWarning,
                ),
                _Fact('Cats', one.cats.title, isWarning: one.cats.isWarning),
                _Fact('Dogs', one.dogs.title, isWarning: one.dogs.isWarning),
                if (one.dangerNote != null) ...[
                  const SizedBox(height: 6),
                  Text(one.dangerNote!),
                ],
                const SizedBox(height: 6),
                Text(
                  'This is no medical advice. If somebody ate a plant and '
                  'feels ill, call a doctor or a vet.',
                  style: text.bodySmall,
                ),
              ],
            ),
            card('Water', [
              ('Water again', one.dryness.title),
              ('Tip', one.waterNote),
              ('Too much', one.tooMuchWater),
              ('Too little', one.tooLittleWater),
              ('In the monsoon', one.monsoon),
            ]),
            card('Light and place', [
              ('Best', one.light?.title),
              (
                'Also fine',
                one.lightTolerated.map((level) => level.title).join(', '),
              ),
              ('Note', one.lightNote),
              ('Places', one.places.map((place) => place.title).join(', ')),
              ('Grows', one.growsIn.map((way) => way.formTitle).join(', ')),
              (
                'Not below',
                one.lowestTemperature == null
                    ? null
                    : '${one.lowestTemperature} °C',
              ),
              (
                'Likes',
                one.idealFrom == null || one.idealTo == null
                    ? null
                    : '${one.idealFrom} to ${one.idealTo} °C',
              ),
              ('Humidity', _capital(one.humidity)),
            ]),
            card('Soil and care', [
              ('Soil', one.soil),
              (
                'Fertiliser',
                [
                  if (one.feedEveryWeeks != null)
                    'Every ${one.feedEveryWeeks} weeks.',
                  ?one.feedNote,
                ].join(' '),
              ),
              ('Cutting', one.pruning),
              ('New plants from', one.propagation.join(', ')),
              ('Good to know', one.tip),
            ]),
            card('Growth', [
              (
                'Height',
                one.heightCm == null
                    ? null
                    : 'Up to ${sizeWords(one.heightCm!)}',
              ),
              (
                'Width',
                one.widthCm == null ? null : 'Up to ${sizeWords(one.widthCm!)}',
              ),
              ('Speed', _capital(one.growthSpeed)),
              ('Lives', one.lifespan),
              ('Flowers', monthsWords(one.floweringMonths)),
              ('Fruit', monthsWords(one.fruitingMonths)),
            ]),
            if (one.problems.isNotEmpty || one.pests.isNotEmpty)
              card('When something is wrong', [
                for (final problem in one.problems)
                  (problem.sign, 'Perhaps: ${problem.causes.join(', ')}'),
                ('Pests', one.pests.join(', ')),
              ]),
            if (names.isNotEmpty)
              TitledCard(
                title: 'Names',
                children: [
                  if (one.englishNames.length > 1)
                    _Fact('English', one.englishNames.join(', ')),
                  for (final (language, all) in names) _Fact(language, all),
                  if (areUnchecked) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Some of these names are not checked yet. Is one wrong? '
                      'Tell us on GitHub.',
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            card('Where it belongs', [
              ('Family', one.family),
              ('Comes from', one.origin),
              ('Older names', one.synonyms.join(', ')),
            ]),
            TitledCard(
              title: 'Sources',
              children: [
                for (final source in one.sources)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(source.publisher),
                        SelectableText(source.url, style: text.bodySmall),
                      ],
                    ),
                  ),
                if (one.photo case final photo?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Photo: ${photo.artist}, ${photo.license}, made '
                          'smaller',
                        ),
                        SelectableText(photo.page, style: text.bodySmall),
                      ],
                    ),
                  ),
                Text(
                  'Scientific names follow the World Checklist of Vascular '
                  'Plants by Kew. Many local names come from Wikidata.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: Material(
        color: c.page,
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
            onPressed: () => context.push('/plant/new?species=${one.id}'),
            icon: const Icon(Icons.add),
            label: const Text('Add to my plants'),
          ),
        ),
      ),
    );
  }

  static String? _capital(String? word) => word == null || word.isEmpty
      ? null
      : '${word[0].toUpperCase()}${word.substring(1)}';
}

class _Fact extends StatelessWidget {
  const _Fact(this.name, this.value, {this.isWarning = false});

  final String name;
  final String value;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final style = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: style.bodySmall),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isWarning) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: c.problem,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    value,
                    style: isWarning
                        ? TextStyle(
                            color: c.problem,
                            fontWeight: FontWeight.w600,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.photo, required this.name});

  final SpeciesPhoto photo;
  final String name;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 17),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(Shapes.card),
      boxShadow: PlantColours.of(context).edge,
    ),
    clipBehavior: Clip.antiAlias,
    child: AspectRatio(
      aspectRatio: 4 / 3,
      child: Image.asset(
        photo.asset,
        fit: BoxFit.cover,
        semanticLabel: 'Photo of $name',
      ),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.species, required this.local});

  final Species species;
  final LocalName? local;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    TextStyle white(double size, FontWeight weight) => TextStyle(
      fontFamily: 'Poppins',
      fontSize: size,
      fontWeight: weight,
      height: 1.3,
      color: Colors.white,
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
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        species.name,
                        style: white(26, FontWeight.w700),
                      ),
                    ),
                    if (local != null)
                      Text(
                        '${local!.script}  ${local!.latin}',
                        style: white(17, FontWeight.w600),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      species.scientificName,
                      style: white(
                        14.5,
                        FontWeight.w400,
                      ).copyWith(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
              if (species.photo == null && textScaleOf(context) <= 1.4) ...[
                const SizedBox(width: 12),
                Picture(species.picture, size: 112),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
