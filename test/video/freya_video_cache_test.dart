import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/video/rossi_media_player_adapter.dart';

void main() {
  test(
    'Rossi resolves player scratch files and posters under the Freya cache',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'rossi-freya-video',
      );
      addTearDown(() => directory.delete(recursive: true));
      addTearDown(resetFreyaPathsForTest);
      final cache = p.join(
        directory.path,
        '.freya',
        'projects',
        'rossi',
        'cache',
      );
      setFreyaSnapshotForTest(
        FreyaStorageSnapshot.fromJson({
          'status': 'active',
          'cache_dir': cache,
          'project_root': p.dirname(cache),
          'database_dir': p.join(p.dirname(cache), 'database'),
        }),
      );
      final video = p.join(cache, 'video');
      expect(await rossiVideoCacheDirectory(), video);
      expect(await rossiVideoMaterializer.rootDirectoryProvider!(), video);
      expect(
        await rossiVideoPosterService.cacheDirResolver!(),
        p.join(video, 'posters'),
      );
    },
  );
}
