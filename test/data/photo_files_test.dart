import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:plantcare/data/photo_files.dart';
import 'package:plantcare/domain/calendar_day.dart';

void main() {
  late Directory folder;
  late PhotoFiles files;
  final today = CalendarDay(2027, 1, 20);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('plantcare');
    files = PhotoFiles(Directory('${folder.path}/photos'));
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('pictures come in upright, smaller and without their place', () async {
    final picture = img.Image(width: 3000, height: 1500);
    picture.exif.imageIfd.orientation = 6; // lies on its side
    picture.exif.imageIfd['Make'] = 'SecretPhone';
    picture.exif.gpsIfd.setGpsLocation(latitude: 13.08, longitude: 80.27);
    final source = File('${folder.path}/source.jpg')
      ..writeAsBytesSync(img.encodeJpg(picture));
    expect(img.decodeJpg(source.readAsBytesSync())!.exif.isEmpty, isFalse);

    final photo = await files.import(source.path, today);
    final bytes = File(files.pathOf(photo.file)).readAsBytesSync();
    final kept = img.decodeJpg(bytes)!;
    expect((kept.width, kept.height), (1024, 2048));
    expect(kept.exif.isEmpty, isTrue);
    expect(String.fromCharCodes(bytes), isNot(contains('SecretPhone')));
    final small = img.decodeJpg(
      File(files.pathOf(photo.thumbnail)).readAsBytesSync(),
    )!;
    expect((small.width, small.height), (200, 400));
    expect(source.existsSync(), isTrue);
  });

  test('a file that is no picture is refused and leaves nothing', () async {
    final source = File('${folder.path}/note.jpg')..writeAsStringSync('hello');
    await expectLater(
      files.import(source.path, today),
      throwsA(isA<UnreadablePhotoException>()),
    );
    expect(Directory('${folder.path}/photos').listSync(), isEmpty);
  });

  test('tidying up deletes only old pictures that nobody needs', () async {
    final photos = Directory('${folder.path}/photos')..createSync();
    for (final name in ['needed.jpg', 'gone.jpg', 'note.txt']) {
      File('${photos.path}/$name').writeAsStringSync('x');
    }
    await files.tidy({'needed.jpg'});
    expect(photos.listSync(), hasLength(3));
    final later = DateTime.now().add(const Duration(days: 31));
    await files.tidy({'needed.jpg'}, now: later);
    expect(
      photos.listSync().map((file) => file.uri.pathSegments.last),
      unorderedEquals(['needed.jpg', 'note.txt']),
    );
  });
}
