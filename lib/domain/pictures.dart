import 'garden.dart';

/// Names of the files in `assets/pictures`.
abstract final class Pictures {
  static const pot = 'potted_plant';

  /// The beginnings of words in the name of a plant, English, Hindi and Tamil,
  /// and the picture that fits. The first match counts.
  static const _byWord = {
    // Before the shorter words below that they begin with.
    'potted_plant': ['money', 'zz', 'rubber', 'elastica'],
    // Has "rosa" in its scientific name.
    'hibiscus': ['hibiscus', 'gudhal', 'sembaruthi', 'adenium'],
    'rose': ['rose', 'rosa', 'gulab', 'roja'],
    'tulip': ['tulip'],
    'white_flower': [
      'jasmin',
      'mogra',
      'malli',
      'parijat',
      'nyctanthes',
      'peace',
      'spathiphyllum',
    ],
    'lotus': ['lotus', 'lily', 'lilies', 'kamal'],
    'sunflower': ['sunflower', 'surajmukhi'],
    'cherry_blossom': [
      'cherry',
      'orchid',
      'bougainvillea',
      'catharanthus',
      'sadabahar',
      'periwinkle',
      'portulaca',
    ],
    'blossom': [
      'marigold',
      'tagetes',
      'genda',
      'daisy',
      'chrysanth',
      'crossandra',
      'kanakambaram',
    ],
    'bouquet': ['bouquet', 'mixed', 'geranium', 'petunia', 'ixora'],
    'cactus': [
      'cact',
      'succulent',
      'aloe',
      'jade',
      'crassula',
      'echeveria',
      'curio',
    ],
    'hot_pepper': ['chilli', 'chili', 'mirch', 'capsicum', 'milagai'],
    'tomato': ['tomato', 'tamatar', 'thakkali'],
    'eggplant': ['brinjal', 'eggplant', 'baingan', 'aubergine', 'kathirikai'],
    'cucumber': [
      'cucumber',
      'cucumis',
      'gourd',
      'pumpkin',
      'cucurbita',
      'lagenaria',
      'momordica',
      'luffa',
      'benincasa',
      'trichosanthes',
      'coccinia',
      'karela',
      'lauki',
    ],
    'carrot': ['carrot', 'gajar', 'daucus', 'radish', 'raphanus', 'beet'],
    'garlic': ['garlic', 'lahsun'],
    'onion': ['onion', 'pyaz'],
    'pea_pod': ['pea', 'peas', 'matar', 'okra', 'bhindi', 'abelmoschus'],
    'beans': [
      'bean',
      'phaseolus',
      'lablab',
      'vigna',
      'cyamopsis',
      'guar',
      'moringa',
      'drumstick',
    ],
    'leafy_green': [
      'spinach',
      'spinacia',
      'palak',
      'lettuce',
      'lactuca',
      'amaranth',
      'basella',
      'methi',
      'fenugreek',
      'betel',
      'coriander',
      'cilantro',
    ],
    'herb': [
      'tulsi',
      'basil',
      'mint',
      'mentha',
      'pudina',
      'curry',
      'parsley',
      'thyme',
      'oregano',
      'borage',
      'coleus',
      'lemongrass',
      'cymbopogon',
      'fern',
      'herb',
    ],
    'lemon': ['lemon', 'lime', 'nimbu'],
    'tangerine': ['orange', 'citrus', 'tangerine'],
    'mango': ['mango', 'mangifera', 'papaya', 'carica'],
    'red_apple': ['apple', 'pomegranate', 'punica'],
    'banana': ['banana', 'musa'],
    'coconut': ['coconut', 'cocos'],
    'palm_tree': ['palm', 'areca'],
    'evergreen_tree': ['pine', 'cypress', 'araucaria'],
    'deciduous_tree': [
      'ficus',
      'neem',
      'bonsai',
      'tree',
      'banyan',
      'guava',
      'amla',
      'gooseberry',
    ],
    'seedling': ['seed', 'sprout', 'cutting', 'baby'],
  };

  /// Short beginnings are whole words, or "pea" would be in "peace".
  static bool _fits(String word, String start) =>
      start.length <= 4 ? word == start : word.startsWith(start);

  static String of(Plant plant) =>
      forPlant(plant.name, plant.scientificName, plant.growsIn);

  static String forPlant(
    String name, [
    String? scientificName,
    GrowsIn growsIn = GrowsIn.pot,
  ]) {
    final words = '$name ${scientificName ?? ''}'.toLowerCase().split(
      RegExp(r'[^\p{L}]+', unicode: true),
    );
    for (final MapEntry(key: picture, value: starts) in _byWord.entries) {
      if (words.any((word) => starts.any((start) => _fits(word, start)))) {
        return picture;
      }
    }
    return switch (growsIn) {
      GrowsIn.pot || GrowsIn.hanging => pot,
      GrowsIn.ground => 'deciduous_tree',
      GrowsIn.water => 'herb',
    };
  }
}
