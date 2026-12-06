import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/service/download/download_metadata_writer.dart';
import 'package:zephyr/service/download/managed_download_paths.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/util/storage/get_path.dart';

import '../test_helper.dart';

void main() {
  test('only the current managed download tree can be mutated', () async {
    final temp = await Directory.systemTemp.createTemp('freya-download-');
    addTearDown(() => temp.delete(recursive: true));
    final root = await Directory(
      p.join(temp.path, 'freya', 'files', 'downloads'),
    ).create(recursive: true);
    final breeze = await Directory(p.join(temp.path, 'breeze', 'downloads'))
        .create(recursive: true);
    final comic = await Directory(p.join(root.path, 'source', 'comic'))
        .create(recursive: true);
    Future<bool> directory(String target) => isManagedDownloadMutation(
      root.path,
      target,
      leafType: FileSystemEntityType.directory,
    );
    Future<bool> file(String target) => isManagedDownloadMutation(
      root.path,
      target,
      leafType: FileSystemEntityType.file,
    );
    expect(await directory(comic.path), isTrue);
    expect(await file(p.join(comic.path, 'original.json')), isTrue);
    expect(await directory(root.path), isFalse);
    expect(await directory(breeze.path), isFalse);
    expect(await directory(p.join(root.path, '..', 'downloads-old')), isFalse);
    final link = await Link(p.join(root.path, 'redirect')).create(breeze.path);
    expect(await directory(link.path), isFalse);
    expect(await directory('${link.path}/../source/comic'), isFalse);
    expect(
      await file(p.join(link.path, 'some-book', 'original.json')),
      isFalse,
    );
    final metaLink = await Link(p.join(comic.path, 'meta.json'))
        .create(p.join(breeze.path, 'meta.json'));
    expect(await file(metaLink.path), isFalse);
  }, skip: Platform.isWindows ? 'Symlink creation requires privileges' : false);

  test(
    'deleting a Rossi download leaves its old Breeze files in place',
    () async {
      await initRustLib();
      final scratch = await Directory.systemTemp.createTemp('freya-cleanup-');
      addTearDown(() => scratch.delete(recursive: true));
      final downloads = p.join(scratch.path, 'freya', 'files', 'downloads');
      debugDownloadRootPath = downloads;
      addTearDown(() => debugDownloadRootPath = null);
      final source = encodePath(path: 'test-source');
      final comic = encodePath(path: 'test-comic');
      final old = await File(
        p.join(
          scratch.path,
          'breeze',
          'files',
          'downloads',
          source,
          comic,
          '01.webp',
        ),
      ).create(recursive: true);
      await old.writeAsString('Breeze copy');
      final active = await File(p.join(downloads, source, comic, '01.webp'))
          .create(recursive: true);
      await active.writeAsString('Rossi copy');

      await deleteComicDownloadDirectory(
        'test-source',
        'test-comic',
        legacyStorageRoot: old.parent.path,
      );
      expect(await old.readAsString(), 'Breeze copy');
      expect(await active.exists(), isFalse);
    },
  );

  test(
    'metadata only writes to a download owned by the current root',
    () async {
      await TestDatabaseHelper.setUpTestDatabase();
      addTearDown(TestDatabaseHelper.tearDownTestDatabase);
      final scratch = TestDatabaseHelper.tempPath;
      final downloads = p.join(scratch, 'freya', 'files', 'downloads');
      debugDownloadRootPath = downloads;
      addTearDown(() => debugDownloadRootPath = null);
      final upstream = Directory(p.join(scratch, 'breeze', 'book'));
      await upstream.create(recursive: true);
      final upstreamFile = File(
        p.join(upstream.path, downloadOriginalComicInfoFile),
      );
      await upstreamFile.writeAsString('original Breeze metadata');
      final fixture = createTestDownload(
        'test:comic',
        storageRoot: upstream.path,
      )..detailJson = '{}';
      await database.downloads.put(fixture);

      await expectLater(
        writeDownloadComicMetadata(fixture.uniqueKey),
        throwsA(isA<FileSystemException>()),
      );
      expect(await upstreamFile.readAsString(), 'original Breeze metadata');

      fixture.storageRoot = p.join(downloads, 'source', 'comic');
      await database.downloads.put(fixture);
      await writeDownloadComicMetadata(fixture.uniqueKey);
      expect(
        await File(p.join(fixture.storageRoot, downloadOriginalComicInfoFile))
            .exists(),
        isTrue,
      );
      expect(
        await File(p.join(fixture.storageRoot, downloadProcessedComicInfoFile))
            .exists(),
        isTrue,
      );
    },
  );
}
