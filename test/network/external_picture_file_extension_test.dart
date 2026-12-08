import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/http/picture/external_picture_file.dart';

void main() {
  group('ExternalPictureFile.extensionFor', () {
    test('virtual ugoira URL keeps resolved GIF extension, never jpg', () {
      expect(
        ExternalPictureFile.extensionFor(
          'ptilo-ugoira://987654',
          '/tmp/ptilo_ugoira_gif_cache/ugoira_987654.gif',
        ),
        'gif',
      );
    });

    test('virtual ugoira URL follows resolved mp4/webp', () {
      expect(
        ExternalPictureFile.extensionFor('ptilo-ugoira://1', '/x/a.MP4'),
        'mp4',
      );
      expect(
        ExternalPictureFile.extensionFor('ptilo-ugoira://1', '/x/a.webp'),
        'webp',
      );
    });

    test('virtual ugoira URL falls back to gif for unknown resolved file', () {
      expect(
        ExternalPictureFile.extensionFor('ptilo-ugoira://1', '/x/cover.jpg'),
        'gif',
      );
    });

    test('regular URLs keep URL-derived extension', () {
      expect(ExternalPictureFile.extensionFor('https://i/a_p0.png', '/c'), 'png');
      expect(ExternalPictureFile.extensionFor('https://i/a.mp4', '/c'), 'mp4');
      expect(ExternalPictureFile.extensionFor('https://i/a_p0.jpg', '/c'), 'jpg');
      expect(ExternalPictureFile.extensionFor('https://i/a', '/c.gif'), 'jpg');
    });
  });
}
