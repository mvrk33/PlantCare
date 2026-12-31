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

/// The language of the names beside the English ones. Null if the phone does
/// not tell and nobody has chosen: a guess would be wrong for most.
final nameLanguageProvider =
    AsyncNotifierProvider<NameLanguages, NameLanguage?>(NameLanguages.new);

class NameLanguages extends AsyncNotifier<NameLanguage?> {
  static const _key = 'nameLanguage';
  static const _none = 'none';

  @override
  Future<NameLanguage?> build() async {
    final all = NameLanguage.values.asNameMap();
    final stored = await ref.watch(deviceMemoryProvider).read(_key);
    if (stored == _none) return null;
    if (all[stored] case final language?) return language;
    // Many use a phone in English and have added their own language below it.
    for (final locale in PlatformDispatcher.instance.locales) {
      if (all[locale.languageCode] case final language?) return language;
    }
    return null;
  }

  Future<void> choose(NameLanguage? language) async {
    state = AsyncData(language);
    await ref.read(deviceMemoryProvider).write(_key, language?.name ?? _none);
  }
}
