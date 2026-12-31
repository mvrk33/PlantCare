import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/ui/pictures.dart';

void main() {
  test('a picture fits the name of the plant', () {
    expect(Pictures.forPlant('Tulsi by the window'), 'herb');
    expect(Pictures.forPlant('Red rose'), 'rose');
    expect(
      Pictures.forPlant('Chinese hibiscus', 'Hibiscus × rosa-sinensis'),
      'hibiscus',
    );
    expect(Pictures.forPlant('Mogra'), 'white_flower');
    expect(Pictures.forPlant('Big one', 'Ficus lyrata'), 'deciduous_tree');
    expect(Pictures.forPlant('Hibiscus', null, GrowsIn.ground), 'hibiscus');
    expect(Pictures.forPlant('Shrub', null, GrowsIn.ground), 'deciduous_tree');
    expect(Pictures.forPlant('First plant'), Pictures.pot);
    // Not in the middle of a word.
    expect(Pictures.forPlant('Primrose'), Pictures.pot);
    expect(Pictures.forPlant(''), Pictures.pot);
  });

  test('every picture that is named exists', () {
    final names = {
      for (final file in Directory('assets/pictures').listSync())
        file.uri.pathSegments.last,
    };
    final used = RegExp(r"(?:Picture\(\s*|picture: |\bat\(\s*)'([a-z_]+)'");
    for (final word in [
      'rose',
      'tulip',
      'lotus',
      'jasmin',
      'daisy',
      'mixed',
      'mint',
      'mango',
      'lemon',
      'apple',
      'palm',
      'pine',
      'neem',
      'seed',
      'x',
    ]) {
      expect(names, contains('${Pictures.forPlant(word)}.webp'));
    }
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in used.allMatches(file.readAsStringSync())) {
        expect(names, contains('${match[1]}.webp'), reason: file.path);
      }
    }
  });
}
