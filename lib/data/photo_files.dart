import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../domain/calendar_day.dart';
import '../domain/garden.dart';
import 'plant_store.dart';

/// The picture could not be read.
final class UnreadablePhotoException implements Exception {
  const UnreadablePhotoException();
}

/// Keeps pictures in a folder of the app.
class PhotoFiles {
  const PhotoFiles(this.folder);

  final Directory folder;

  static const _longSide = 2048;
  static const _thumbnailSide = 400;

  String pathOf(String name) => p.join(folder.path, name);

  /// Copies a picture in, upright, smaller, and without its metadata, which
  /// can hold the place where it was taken.
  Future<PlantPhoto> import(String source, CalendarDay takenOn) async {
    final id = PlantStore.newId();
    final photo = PlantPhoto(
      id: id,
      takenOn: takenOn,
      file: '$id.jpg',
      thumbnail: '${id}_small.jpg',
    );
    await folder.create(recursive: true);
    final file = pathOf(photo.file);
    final thumbnail = pathOf(photo.thumbnail);
    await Isolate.run(() => _write(source, file, thumbnail));
    return photo;
  }

  static void _write(String source, String file, String thumbnail) {
    img.Image? picture;
    try {
      picture = img.decodeImage(File(source).readAsBytesSync());
    } on Object {
      // The decoder fails in many ways on damaged files.
      picture = null;
    }
    if (picture == null) throw const UnreadablePhotoException();
    final upright = img.bakeOrientation(picture)
      ..exif.clear()
      ..iccProfile = null
      ..textData = null;
    File(file).writeAsBytesSync(
      img.encodeJpg(_fit(upright, _longSide), quality: 85),
      flush: true,
    );
    File(thumbnail).writeAsBytesSync(
      img.encodeJpg(_fit(upright, _thumbnailSide), quality: 80),
      flush: true,
    );
  }

  static img.Image _fit(img.Image picture, int side) {
    if (picture.width <= side && picture.height <= side) return picture;
    return picture.width >= picture.height
        ? img.copyResize(
            picture,
            width: side,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            picture,
            height: side,
            interpolation: img.Interpolation.average,
          );
  }

  /// Deletes pictures that nothing points to. Only old ones, as a new one may
  /// still wait for its entry.
  Future<void> tidy(Set<String> needed, {DateTime? now}) async {
    if (!await folder.exists()) return;
    final limit = (now ?? DateTime.now()).subtract(PlantStore.keepRemoved);
    await for (final entry in folder.list()) {
      if (entry is File &&
          p.extension(entry.path) == '.jpg' &&
          !needed.contains(p.basename(entry.path)) &&
          (await entry.lastModified()).isBefore(limit)) {
        await entry.delete();
      }
    }
  }
}
