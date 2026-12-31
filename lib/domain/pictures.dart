import 'garden.dart';

/// Names of the files in `assets/pictures`.
abstract final class Pictures {
  static const pot = 'potted_plant';

  /// The beginnings of words in the name of a plant, English, Hindi and Tamil,
  /// and the picture that fits. The first match counts.
  static const _byWord = {
    'rose': ['rose', 'gulab', 'roja'],
    'tulip': ['tulip'],
    'lotus': ['lotus', 'lily', 'lilies', 'kamal'],
    'cherry_blossom': ['jasmin', 'mogra', 'malli', 'cherry', 'orchid'],
    'blossom': [
      'hibiscus',
      'gudhal',
      'marigold',
      'genda',
      'daisy',
      'sunflower',
      'chrysanth',
    ],
    'bouquet': ['bouquet', 'mixed', 'geranium', 'petunia'],
    'herb': [
      'tulsi',
      'basil',
      'mint',
      'pudina',
      'curry',
      'coriander',
      'parsley',
      'thyme',
      'oregano',
      'herb',
    ],
    'mango': ['mango'],
    'tangerine': ['orange', 'lemon', 'lime', 'nimbu', 'citrus', 'tangerine'],
    'red_apple': ['apple', 'pomegranate'],
    'palm_tree': ['palm', 'areca', 'banana', 'coconut'],
    'evergreen_tree': ['pine', 'cypress', 'araucaria'],
    'deciduous_tree': ['ficus', 'neem', 'bonsai', 'tree', 'banyan'],
    'seedling': ['seed', 'sprout', 'cutting', 'baby'],
  };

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
      if (words.any((word) => starts.any(word.startsWith))) return picture;
    }
    return switch (growsIn) {
      GrowsIn.pot || GrowsIn.hanging => pot,
      GrowsIn.ground => 'deciduous_tree',
      GrowsIn.water => 'herb',
    };
  }
}
