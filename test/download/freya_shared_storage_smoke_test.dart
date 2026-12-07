import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/service/app_identity/identity_paths.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';

import '../test_helper.dart';

class _QaPaths extends PathProviderPlatform {
  _QaPaths(this.cache);
  final String cache;

  @override
  Future<String?> getApplicationCachePath() async => cache;
}

void main() {
  final phase = Platform.environment['ROSSI_FREYA_QA_PHASE'];
  test(
    'activated route and read-only fallback share progress across runs',
    () async {
      final home = Platform.environment['HOME']!;
      // The runner creates this token only in an isolated HOME.
      expect(p.basename(home), startsWith('freya-shared-'));
      expect(
        await File(p.join(home, '.freya-storage-smoke')).readAsString(),
        'temporary',
      );
      final support = p.join(home, 'Library', 'Application Support');
      final root = p.join(home, '.freya', 'projects', 'rossi');
      expect(await applicationDataRoot(), root);
      expect(await getDbPath(), p.join(root, 'database'));
      PathProviderPlatform.instance = _QaPaths(p.join(home, 'qa-cache'));
      final library = await Database.open(
        path: p.join(await getDbPath(), 'breeze_db.sqlite3'),
        legacyObjectBoxDir: p.join(root, 'non-existent-legacy'),
      );
      database = library;
      addTearDown(library.close);

      const store = DownloadAssetStoreFixture();
      final from = store.from;
      final comic = store.comic;
      final key = '$from:$comic';
      final assetStore = store.build();
      final managed = File(await assetStore.canonicalDownloadPath());
      final relative = p.relative(managed.path, from: await getDownloadPath());
      final breeze = File(
        p.join(support, 'com.zephyr.breeze', 'files', 'downloads', relative),
      );

      Future<String> read() => getCachePicture(
        from: from,
        cartoonId: comic,
        storageChapterId: store.chapter,
        path: store.page,
      );
      Future<String> probe() => findCachedPicturePath(
        from: from,
        cartoonId: comic,
        storageChapterId: store.chapter,
        path: store.page,
      );
      Future<void> progress(int page) async {
        final old = await library.histories.getByKey(key);
        await library.histories.put(
          (old ?? createTestHistory(key))..pageIndex = page,
        );
      }

      switch (phase) {
        case 'seed':
          // Single-install case: no Breeze application or upstream files needed.
          await managed.create(recursive: true);
          await managed.writeAsString('managed');
          expect(await probe(), managed.path);
          expect(await breeze.exists(), isFalse);
          await managed.delete();
          await breeze.create(recursive: true);
          await breeze.writeAsString('upstream');
          await library.downloads.put(
            createTestDownload(key, storageRoot: breeze.parent.parent.path),
          );
          expect(await read(), breeze.path);
          expect(await probe(), breeze.path);
          expect(await assetStore.findExistingDownload(), isNull);
          expect(await managed.exists(), isFalse);
          await progress(17);
        case 'resume':
          expect((await library.histories.getByKey(key))?.pageIndex, 17);
          expect(await read(), breeze.path);
          await managed.create(recursive: true);
          await managed.writeAsString('managed');
          expect(await probe(), managed.path);
          await deleteComicDownloadDirectory(
            from,
            comic,
            legacyStorageRoot: breeze.parent.parent.path,
          );
          expect(await managed.exists(), isFalse);
          expect(await breeze.readAsString(), 'upstream');
          await progress(31);
        case 'check':
          expect((await library.histories.getByKey(key))?.pageIndex, 31);
          expect(await probe(), breeze.path);
          final download = (await library.downloads.getByKey(key))!;
          download.deleted = true;
          await library.downloads.put(download);
          expect(await probe(), isEmpty);
          expect(await breeze.readAsString(), 'upstream');
        default:
          fail('unknown Freya QA phase');
      }
      // Both entrances went through applicationDataRoot, not a per-bundle store.
      expect(
        await Directory(p.join(support, 'com.hibernalglow.rossi')).exists(),
        isFalse,
      );
      expect(
        await Directory(p.join(support, 'com.hibernalglow.venire')).exists(),
        isFalse,
      );
    },
    skip: phase == null || !Platform.isMacOS
        ? 'Run from the temporary-HOME Freya smoke runner'
        : false,
  );
}

class DownloadAssetStoreFixture {
  const DownloadAssetStoreFixture();
  String get from => 'fixture';
  String get comic => 'freya-comic';
  String get chapter => 'first-episode';
  String get page => '001.webp';

  DownloadAssetStore build() => DownloadAssetStore(
    from: from,
    path: page,
    cartoonId: comic,
    chapterId: '',
    storageChapterId: chapter,
    pictureType: PictureType.page,
  );
}
