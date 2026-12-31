import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Poppins', 'assets/fonts/Poppins-OFL.txt'),
      ('Fluent Emoji', 'assets/pictures/LICENSE.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(file));
    }
  });
  runApp(const PlantCareApp());
}
