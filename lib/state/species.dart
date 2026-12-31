import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/garden.dart';
import '../domain/species.dart';
import 'providers.dart';

/// The plants that come with the app. Kept for as long as it runs.
final speciesProvider = FutureProvider<SpeciesLibrary>((ref) async {
  final text = await rootBundle.loadString('assets/species/plants.json');
  final json = jsonDecode(text) as Map<String, Object?>;
  return SpeciesLibrary([
    for (final plant in json['plants']! as List)
      Species.fromJson(plant as Map<String, Object?>),
  ]);
});

/// A photo of the same kind of plant, for as long as the user has none.
final examplePhotoProvider = Provider.family<String?, String?>((ref, name) {
  if (name == null) return null;
  final library = ref.watch(speciesProvider).value;
  return library
      ?.of(Plant(id: '', name: '', scientificName: name))
      ?.photo
      ?.asset;
});

/// Which names of plants come first. Asked once, and kept in the settings.
final plantNamesProvider = AsyncNotifierProvider<PlantNamesKeeper, PlantNames>(
  PlantNamesKeeper.new,
);

class PlantNamesKeeper extends AsyncNotifier<PlantNames> {
  static const _language = 'nameLanguage';
  static const _script = 'nameInScript';
  static const _english = 'none';

  @override
  Future<PlantNames> build() async {
    final memory = ref.watch(deviceMemoryProvider);
    final all = NameLanguage.values.asNameMap();
    final stored = await memory.read(_language);
    if (stored != null) {
      return PlantNames(
        language: all[stored],
        isInScript: await memory.read(_script) == true,
      );
    }
    // Many use a phone in English and have added their own language below it.
    // It is only offered, for a wrong guess would annoy.
    return PlantNames(
      language: PlatformDispatcher.instance.locales
          .map((locale) => all[locale.languageCode])
          .nonNulls
          .firstOrNull,
      isAsked: false,
    );
  }

  Future<void> choose(
    NameLanguage? language, {
    required bool isInScript,
  }) async {
    final memory = ref.read(deviceMemoryProvider);
    await memory.write(_script, isInScript);
    await memory.write(_language, language?.name ?? _english);
    state = AsyncData(PlantNames(language: language, isInScript: isInScript));
  }
}
