import 'care_rule.dart';
import 'garden.dart';
import 'pictures.dart';
import 'water_quality.dart';

enum Danger {
  toxic,
  mildlyToxic,

  /// Two sources say so. It is still no promise.
  notKnownToxic,
  unknown;

  bool get isWarning => this == toxic || this == mildlyToxic;
}

enum LightLevel { low, medium, brightIndirect, someSun, fullSun }

enum PlantPlace { indoor, balcony, terrace, garden }

/// The languages that plants have names in.
enum NameLanguage {
  hi('Hindi', 'हिन्दी'),
  ta('Tamil', 'தமிழ்'),
  te('Telugu', 'తెలుగు'),
  kn('Kannada', 'ಕನ್ನಡ'),
  ml('Malayalam', 'മലയാളം'),
  bn('Bengali', 'বাংলা'),
  mr('Marathi', 'मराठी'),
  gu('Gujarati', 'ગુજરાતી'),
  pa('Punjabi', 'ਪੰਜਾਬੀ'),
  or('Odia', 'ଓଡ଼ିଆ');

  const NameLanguage(this.title, this.own);

  final String title;
  final String own;
}

final class LocalName {
  const LocalName(this.script, this.latin, {this.isChecked = true});

  final String script;
  final String latin;

  /// Whether a source or Wikidata has it too.
  final bool isChecked;
}

/// A photo from Wikimedia Commons. Its licence asks to name who took it.
final class SpeciesPhoto {
  const SpeciesPhoto({
    required this.asset,
    required this.artist,
    required this.license,
    required this.page,
  });

  final String asset;
  final String artist;
  final String license;

  /// Where the original is, with the full licence.
  final String page;
}

final class SpeciesSource {
  const SpeciesSource(this.publisher, this.url);

  final String publisher;
  final String url;
}

/// What is known about a kind of plant. What nobody knows is null or empty, and
/// is never guessed. See docs/PLANT_DATA.md.
final class Species {
  Species._(
    Map<String, Object?> json, {
    required this.localNames,
    required this.dryness,
  }) : id = json['id']! as String,
       scientificName = json['scientificName']! as String,
       synonyms = _texts(json['synonyms']),
       englishNames = _texts(json['englishNames']),
       family = json['family']! as String,
       isFromIndia = json['nativeToIndia'] as bool?,
       origin = json['origin'] as String?,
       category = json['category']! as String,
       places = {
         for (final place in _texts(json['places']))
           PlantPlace.values.byName(place),
       },
       growsIn = [
         for (final way in _texts(json['growsIn'])) GrowsIn.values.byName(way),
       ],
       description = json['description']! as String,
       light = _light(_map(json['light'])['best']),
       lightTolerated = [
         for (final level in _texts(_map(json['light'])['tolerates']))
           _light(level)!,
       ],
       lightNote = _map(json['light'])['note'] as String?,
       waterNote = _map(json['water'])['note'] as String?,
       tooMuchWater = _map(json['water'])['tooMuch'] as String?,
       tooLittleWater = _map(json['water'])['tooLittle'] as String?,
       monsoon = json['monsoonCare'] as String?,
       lowestTemperature = _map(json['temperatureC'])['min'] as int?,
       idealFrom = _map(json['temperatureC'])['idealFrom'] as int?,
       idealTo = _map(json['temperatureC'])['idealTo'] as int?,
       humidity = json['humidity'] as String?,
       soil = json['soil'] as String?,
       feedEveryWeeks = _map(json['feeding'])['everyWeeks'] as int?,
       feedNote = _map(json['feeding'])['note'] as String?,
       pruning = json['pruning'] as String?,
       floweringMonths = _numbers(json['floweringMonths']),
       fruitingMonths = _numbers(json['fruitingMonths']),
       heightCm = (_map(json['matureSizeCm'])['height'] as num?)?.round(),
       widthCm = (_map(json['matureSizeCm'])['width'] as num?)?.round(),
       growthSpeed = json['growthSpeed'] as String?,
       lifespan = json['lifespan'] as String?,
       propagation = _texts(json['propagation']),
       pests = _texts(json['commonPests']),
       problems = [
         for (final problem in (json['commonProblems'] as List?) ?? const [])
           (
             sign: _map(problem)['sign']! as String,
             causes: _texts(_map(problem)['likelyCauses']),
           ),
       ],
       people = _danger(_map(json['toxicity'])['people']),
       cats = _danger(_map(json['toxicity'])['cats']),
       dogs = _danger(_map(json['toxicity'])['dogs']),
       dangerNote = _map(json['toxicity'])['note'] as String?,
       tip = json['tip'] as String?,
       photo = switch (json['photo']) {
         {
           'artist': final String artist,
           'license': final String license,
           'page': final String page,
         } =>
           SpeciesPhoto(
             asset: 'assets/species/photos/${json['id']}.webp',
             artist: artist,
             license: license,
             page: page,
           ),
         _ => null,
       },
       waterNeeds = WaterNeeds(
         salt: switch (_map(json['waterQuality'])['salt']) {
           null => null,
           final name => SaltTolerance.values.byName(name as String),
         },
         avoid: {
           for (final one in _texts(_map(json['waterQuality'])['avoid']))
             WaterTrouble.values.byName(one),
         },
         isByRelative: _map(json['waterQuality'])['byRelative'] == true,
       ),
       isReviewed = json['isReviewed'] == true,
       sources = [
         for (final source in (json['sources']! as List))
           SpeciesSource(
             _map(source)['publisher']! as String,
             _map(source)['url']! as String,
           ),
       ];

  factory Species.fromJson(Map<String, Object?> json) {
    final supported = {
      for (final source in json['sources']! as List)
        ..._texts(_map(source)['supports']),
    };
    final facts = Map.of(json);
    for (final field in const [
      'growthSpeed',
      'lifespan',
      'matureSizeCm',
      'floweringMonths',
      'fruitingMonths',
    ]) {
      if (!supported.contains(field)) facts.remove(field);
    }
    return Species._(
      facts,
      dryness: Dryness.values.byName(_map(json['water'])['dryness']! as String),
      localNames: {
        for (final MapEntry(:key, :value) in _map(json['localNames']).entries)
          NameLanguage.values.byName(key): [
            for (final name in value! as List)
              LocalName(
                _map(name)['script']! as String,
                _map(name)['latin']! as String,
                isChecked: _map(name)['unchecked'] != true,
              ),
          ],
      },
    );
  }

  static Map<String, Object?> _map(Object? json) =>
      (json as Map<String, Object?>?) ?? const {};
  static List<String> _texts(Object? json) =>
      ((json as List?) ?? const []).cast<String>();
  static List<int> _numbers(Object? json) =>
      ((json as List?) ?? const []).cast<int>();

  static LightLevel? _light(Object? name) => switch (name) {
    null => null,
    'low' => LightLevel.low,
    'medium' => LightLevel.medium,
    'bright_indirect' => LightLevel.brightIndirect,
    'some_sun' => LightLevel.someSun,
    'full_sun' => LightLevel.fullSun,
    _ => throw FormatException('light', name),
  };

  static Danger _danger(Object? name) => switch (name) {
    'toxic' => Danger.toxic,
    'mildly_toxic' => Danger.mildlyToxic,
    'not_known_toxic' => Danger.notKnownToxic,
    'unknown' || null => Danger.unknown,
    _ => throw FormatException('toxicity', name),
  };

  final String id;
  final String scientificName;
  final List<String> synonyms;
  final List<String> englishNames;
  final Map<NameLanguage, List<LocalName>> localNames;
  final String family;
  final bool? isFromIndia;
  final String? origin;
  final String category;
  final Set<PlantPlace> places;
  final List<GrowsIn> growsIn;
  final String description;
  final LightLevel? light;
  final List<LightLevel> lightTolerated;
  final String? lightNote;

  /// Our reading of what the sources say about water. Learning goes on from
  /// there.
  final Dryness dryness;
  final String? waterNote;
  final String? tooMuchWater;
  final String? tooLittleWater;
  final String? monsoon;
  final int? lowestTemperature;
  final int? idealFrom;
  final int? idealTo;
  final String? humidity;
  final String? soil;
  final int? feedEveryWeeks;
  final String? feedNote;
  final String? pruning;
  final List<int> floweringMonths;
  final List<int> fruitingMonths;
  final int? heightCm;
  final int? widthCm;
  final String? growthSpeed;
  final String? lifespan;
  final List<String> propagation;
  final List<String> pests;
  final List<({String sign, List<String> causes})> problems;
  final Danger people;
  final Danger cats;
  final Danger dogs;
  final String? dangerNote;
  final String? tip;
  final SpeciesPhoto? photo;

  /// Which water it takes, also when nothing is known.
  final WaterNeeds waterNeeds;

  /// Whether somebody who knows plants has checked it.
  final bool isReviewed;
  final List<SpeciesSource> sources;

  String get name => englishNames.firstOrNull ?? scientificName;

  /// Whether people eat some part of it, so that "unknown" would sound odd.
  bool get isFood => const {'herb', 'vegetable', 'fruit'}.contains(category);

  /// The drawn picture, for where there is no photo.
  String get picture {
    final named = Pictures.forPlant(name, scientificName);
    if (named != Pictures.pot) return named;
    return switch (category) {
      'flower' => 'blossom',
      'fruit' => 'mango',
      'tree' => 'deciduous_tree',
      'palm' => 'palm_tree',
      'herb' || 'fern' => 'herb',
      'vegetable' => 'leafy_green',
      'succulent' => 'cactus',
      _ => Pictures.pot,
    };
  }

  bool get hasWarning => people.isWarning || cats.isWarning || dogs.isWarning;

  /// Its name in any language, in English letters, that begins with [text].
  String? nameLike(String text) {
    final asked = text.trim().toLowerCase();
    if (asked.isEmpty) return null;
    return [
      ...englishNames,
      for (final names in localNames.values)
        for (final name in names) name.latin,
    ].where((name) => name.toLowerCase().startsWith(asked)).firstOrNull;
  }

  LocalName? nameIn(NameLanguage? language) =>
      localNames[language]?.firstOrNull;
}

/// Which name of a plant comes first.
final class PlantNames {
  const PlantNames({
    this.language,
    this.isInScript = false,
    this.isAsked = true,
  });

  /// Null for English.
  final NameLanguage? language;

  /// In the letters of [language], and not in English ones.
  final bool isInScript;

  /// Whether the user has chosen, so that nobody is asked twice.
  final bool isAsked;

  String? _own(Species one) {
    final name = one.nameIn(language);
    return isInScript ? name?.script : name?.latin;
  }

  String of(Species one) => _own(one) ?? one.name;

  /// The other names, for below.
  String others(Species one) =>
      {if (_own(one) != null) one.name, one.scientificName}.join(' · ');
}

/// All kinds of plants that the app knows.
final class SpeciesLibrary {
  SpeciesLibrary(List<Species> species)
    : all = [...species]..sort((a, b) => a.name.compareTo(b.name)) {
    for (final one in all) {
      _byId[one.id] = one;
      _words[one] = {
        for (final name in [
          ...one.englishNames,
          one.scientificName,
          ...one.synonyms,
          for (final names in one.localNames.values)
            for (final name in names) ...[name.latin, name.script],
        ])
          _plain(name),
      };
      for (final name in [one.scientificName, ...one.synonyms]) {
        _byScientific.putIfAbsent(_plain(name), () => one);
      }
    }
    // An accepted name beats a synonym of another plant.
    for (final one in all) {
      _byScientific[_plain(one.scientificName)] = one;
    }
  }

  final List<Species> all;
  final _byId = <String, Species>{};
  final _byScientific = <String, Species>{};
  final _words = <Species, Set<String>>{};

  Species? byId(String? id) => _byId[id];

  /// The kind of a plant, by the scientific name that the user gave it.
  Species? of(Plant plant) => switch (plant.scientificName) {
    final name? => _byScientific[_plain(name)],
    null => null,
  };

  /// The best first. Finds every language, in its own and in English letters.
  List<Species> search(String text) {
    final asked = _plain(text);
    if (asked.isEmpty) return all;
    final found = <(int, Species)>[];
    for (final one in all) {
      var best = 9;
      for (final name in _words[one]!) {
        final rank = name == asked
            ? 0
            : name.startsWith(asked)
            ? 1
            : name.contains(' $asked')
            ? 2
            : asked.length >= 4 && name.contains(asked)
            ? 3
            : 9;
        if (rank < best) best = rank;
      }
      if (best < 9) found.add((best, one));
    }
    // Stable, so the same rank stays in the order of the names.
    return [
      for (var rank = 0; rank < 9; rank++)
        for (final (own, one) in found)
          if (own == rank) one,
    ];
  }

  static const _marks = {
    'āàáâä': 'a',
    'ēèéêë': 'e',
    'īìíîï': 'i',
    'ōòóôö': 'o',
    'ūùúûü': 'u',
    'ṭ': 't',
    'ḍ': 'd',
    'ṇñṅ': 'n',
    'śṣ': 's',
    'ḷ': 'l',
    'ṛ': 'r',
  };

  static String _plain(String text) {
    var plain = text.toLowerCase();
    for (final MapEntry(key: marked, value: letter) in _marks.entries) {
      for (final mark in marked.split('')) {
        plain = plain.replaceAll(mark, letter);
      }
    }
    return plain
        .replaceAll(RegExp("[×.,'’()-]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
