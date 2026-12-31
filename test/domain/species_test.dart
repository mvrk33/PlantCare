import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plantcare/domain/care_rule.dart';
import 'package:plantcare/domain/garden.dart';
import 'package:plantcare/domain/species.dart';
import 'package:plantcare/domain/water_quality.dart';

import '../fake_library.dart';

/// The rules of docs/PLANT_DATA.md, for every plant in the guide.
void main() {
  final json = jsonDecode(
    File('assets/species/plants.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final raw = (json['plants']! as List).cast<Map<String, Object?>>();
  final library = readLibrary();

  test('every plant can be read, and only once', () {
    expect(library.all, hasLength(raw.length));
    expect(raw.length, greaterThanOrEqualTo(75));
    expect({for (final one in library.all) one.id}, hasLength(raw.length));
    expect({
      for (final one in library.all) one.scientificName,
    }, hasLength(raw.length));
    for (final one in library.all) {
      expect(one.id, matches(RegExp(r'^[a-z]+(-[a-z]+)*$')));
      expect(one.places, isNotEmpty, reason: one.id);
      expect(one.growsIn, isNotEmpty, reason: one.id);
    }
  });

  test('nothing is written that the app does not know', () {
    const known = {
      'id', 'scientificName', 'synonyms', 'family', 'englishNames', //
      'localNames', 'nativeToIndia', 'origin', 'category', 'places',
      'growsIn', 'description', 'light', 'water', 'monsoonCare',
      'temperatureC', 'humidity', 'soil', 'feeding', 'repotEveryYears',
      'pruning', 'floweringMonths', 'fruitingMonths', 'matureSizeCm',
      'growthSpeed', 'lifespan', 'propagation', 'commonPests',
      'commonProblems', 'toxicity', 'difficulty', 'tip', 'isReviewed',
      'sources', 'photo', 'waterQuality',
    };
    for (final plant in raw) {
      expect(known, containsAll(plant.keys), reason: '${plant['id']}');
    }
  });

  test('season dates require evidence for the specific field', () {
    final mango = raw.firstWhere((one) => one['id'] == 'mangifera-indica');
    final partial = Species.fromJson({
      ...mango,
      'sources': [
        {
          'publisher': 'Test',
          'url': 'https://example.org',
          'supports': ['floweringMonths'],
        },
      ],
    });
    expect(partial.floweringMonths, isNotEmpty);
    expect(partial.fruitingMonths, isEmpty);
    expect(partial.growthSpeed, isNull);
    for (final one in library.all) {
      for (final months in [one.floweringMonths, one.fruitingMonths]) {
        expect(months, everyElement(inInclusiveRange(1, 12)), reason: one.id);
      }
    }
  });

  test('every plant has sources that others can open', () {
    for (final one in library.all) {
      expect(one.sources.length, greaterThanOrEqualTo(2), reason: one.id);
      for (final source in one.sources) {
        expect(source.url, matches(RegExp(r'^https?://[^\s]+$')));
        expect(source.publisher, isNotEmpty);
      }
    }
  });

  test('nobody is told that a plant is harmless without two sources', () {
    for (final plant in raw) {
      final danger = plant['toxicity'] as Map<String, Object?>? ?? {};
      if (!danger.values.contains('not_known_toxic')) continue;
      final about = [
        for (final source in plant['sources']! as List)
          if (((source as Map)['supports'] as List).any(
            (field) => '$field'.startsWith('toxicity'),
          ))
            source,
      ];
      expect(about.length, greaterThanOrEqualTo(2), reason: '${plant['id']}');
    }
    // A warning always says what for.
    for (final one in library.all.where((one) => one.hasWarning)) {
      expect(one.dangerNote, isNotNull, reason: one.id);
    }
  });

  test('nothing is told about water without a source', () {
    for (final plant in raw) {
      final about = (plant['sources']! as List).where(
        (source) =>
            ((source as Map)['supports'] as List).contains('waterQuality'),
      );
      final water = plant['waterQuality'] as Map<String, Object?>?;
      expect(about.isNotEmpty, water != null, reason: '${plant['id']}');
      if (water == null) continue;
      expect({'salt', 'avoid', 'byRelative'}, containsAll(water.keys));
      expect(library.byId('${plant['id']}')!.waterNeeds.isKnown, isTrue);
    }
    SaltTolerance? salt(String id) => library.byId(id)!.waterNeeds.salt;
    expect(salt('mangifera-indica'), SaltTolerance.sensitive);
    expect(salt('psidium-guajava'), SaltTolerance.tolerant);
    expect(salt('epipremnum-aureum'), isNull);
  });

  test('known dangers are there', () {
    for (final id in [
      'adenium-obesum',
      'epipremnum-aureum',
      'zamioculcas-zamiifolia',
      'catharanthus-roseus',
      'dracaena-trifasciata',
    ]) {
      final one = library.byId(id)!;
      expect(one.people.isWarning, isTrue, reason: id);
      expect(one.cats, Danger.toxic, reason: id);
      expect(one.dogs, Danger.toxic, reason: id);
    }
    for (final id in ['allium-cepa', 'allium-sativum', 'aloe-vera']) {
      expect(library.byId(id)!.dogs, Danger.toxic, reason: id);
    }
  });

  test('local names are in their own script', () {
    const blocks = {
      NameLanguage.hi: (0x900, 0x97f),
      NameLanguage.mr: (0x900, 0x97f),
      NameLanguage.bn: (0x980, 0x9ff),
      NameLanguage.pa: (0xa00, 0xa7f),
      NameLanguage.gu: (0xa80, 0xaff),
      NameLanguage.or: (0xb00, 0xb7f),
      NameLanguage.ta: (0xb80, 0xbff),
      NameLanguage.te: (0xc00, 0xc7f),
      NameLanguage.kn: (0xc80, 0xcff),
      NameLanguage.ml: (0xd00, 0xd7f),
    };
    for (final one in library.all) {
      for (final MapEntry(key: language, value: names)
          in one.localNames.entries) {
        final (from, to) = blocks[language]!;
        for (final name in names) {
          for (final rune in name.script.runes) {
            // Spaces, hyphens, and the marks that join letters.
            if (const {0x20, 0x2d, 0x200c, 0x200d}.contains(rune)) continue;
            expect(
              rune >= from && rune <= to,
              isTrue,
              reason: '${one.id} ${language.name} ${name.script}',
            );
          }
          expect(name.latin, matches(RegExp(r"^[A-Za-z' -]+$")));
        }
      }
    }
  });

  test('is found by any of its names', () {
    for (final (asked, id) in [
      ('tulsi', 'ocimum-tenuiflorum'),
      ('துளசி', 'ocimum-tenuiflorum'),
      ('తులసి', 'ocimum-tenuiflorum'),
      ('Holy bas', 'ocimum-tenuiflorum'),
      ('Ocimum sanctum', 'ocimum-tenuiflorum'),
      ('money pl', 'epipremnum-aureum'),
      ('snake plant', 'dracaena-trifasciata'),
      ('Sansevieria', 'dracaena-trifasciata'),
      ('kari patta', 'bergera-koenigii'),
      ('मोगरा', 'jasminum-sambac'),
      ('rosa-sinensis', 'hibiscus-rosa-sinensis'),
    ]) {
      expect(library.search(asked).first.id, id, reason: asked);
    }
    expect(library.search('no such plant'), isEmpty);
    expect(library.search('  '), hasLength(library.all.length));
  });

  test('a plant knows its kind by either scientific name', () {
    Species? of(String? name) =>
        library.of(Plant(id: '1', name: 'x', scientificName: name));
    expect(of('Ocimum tenuiflorum')?.id, 'ocimum-tenuiflorum');
    expect(of('murraya koenigii ')?.id, 'bergera-koenigii');
    expect(of('Hibiscus rosa-sinensis')?.id, 'hibiscus-rosa-sinensis');
    expect(of('Unknown thing'), isNull);
    expect(of(null), isNull);
  });

  test('those that rot easily are not watered often', () {
    for (final id in [
      'aloe-vera',
      'zamioculcas-zamiifolia',
      'crassula-ovata',
    ]) {
      expect(library.byId(id)!.dryness, Dryness.full);
    }
  });

  test('every plant gets a picture that exists', () {
    for (final one in library.all) {
      final picture = one.picture;
      expect(File('assets/pictures/$picture.webp').existsSync(), isTrue);
    }
  });

  test('every photo is there, and names who took it', () {
    final files = {
      for (final file in Directory('assets/species/photos').listSync())
        'assets/species/photos/${file.uri.pathSegments.last}',
    };
    final free = RegExp(
      r'^(CC0|Public domain|CC BY(-SA)? [1-4](\.\d)?)',
      caseSensitive: false,
    );
    for (final one in library.all) {
      final photo = one.photo;
      if (photo == null) continue;
      expect(files.remove(photo.asset), isTrue, reason: one.id);
      expect(photo.artist, isNotEmpty, reason: one.id);
      expect(photo.license, matches(free), reason: one.id);
      expect(photo.page, startsWith('https://commons.wikimedia.org/'));
      expect(File(photo.asset).lengthSync(), lessThan(120000), reason: one.id);
    }
    // None without its credit.
    expect(files, isEmpty);
  });
}
