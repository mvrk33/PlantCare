import 'dart:convert';
import 'dart:io';

import 'package:plantcare/domain/species.dart';

/// The real one, read without the app.
SpeciesLibrary readLibrary() => SpeciesLibrary([
  for (final plant
      in (jsonDecode(File('assets/species/plants.json').readAsStringSync())
              as Map<String, Object?>)['plants']!
          as List)
    Species.fromJson(plant as Map<String, Object?>),
]);
