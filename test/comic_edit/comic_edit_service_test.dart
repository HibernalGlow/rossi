import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_service.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

import '../support/comic_fixtures.dart';
import '../test_helper.dart';

const _pngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8'
    '/x8AAusB9Wl2nXQAAAAASUVORK5CYII=';

Map<String, dynamic> _detail() => <String, dynamic>{
  'comicInfo': <String, dynamic>{
    'id': 'c1',
    'title': 'Original',
    'description': 'desc',
    'cover': <String, dynamic>{
      'id': 'cover1',
      'url': 'https://example.com/cover.jpg',
      'name': 'cover.jpg',
      'path': 'cover.jpg',
      'extern': <String, dynamic>{'path': 'cover.jpg'},
    },
  },
  'eps': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'ch1',
      'name': '第1话',
      'order': 1,
      'requestId': 'r1',
      'storageChapterId': 's1',
      'logicalKey': 'ch1',
      'groupTitle': '',
      'extern': <String, dynamic>{},
    },
    <String, dynamic>{
      'id': 'ch2',
      'name': '第2话',
      'order': 2,
      'requestId': 'r2',
      'storageChapterId': 's2',
      'logicalKey': 'ch2',
      'groupTitle': '',
      'extern': <String, dynamic>{},
    },
  ],
  'extern': <String, dynamic>{},
};

List<Map<String, dynamic>> _chapters() => <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 's1',
    'name': '第1话',
    'order': 1,
    'logicalKey': 'ch1',
    'taskChapterId': 'r1',
    'storageChapterId': 's1',
    'groupTitle': '',
    'images': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'i1',
        'name': '1.jpg',
        'path': 'p1',
        'url': 'u1',
        'extern': <String, dynamic>{},
      },
      <String, dynamic>{
        'id': 'i2',
        'name': '2.jpg',
        'path': 'p2',
        'url': 'u2',
        'extern': <String, dynamic>{},
      },
    ],
  },
  <String, dynamic>{
    'id': 's2',
    'name': '第2话',
    'order': 2,
    'logicalKey': 'ch2',
    'taskChapterId': 'r2',
    'storageChapterId': 's2',
    'groupTitle': '',
    'images': <Map<String, dynamic>>[],
  },
];

Future<UnifiedComicDownload> _insertRecord({
  Map<String, dynamic>? cover,
}) async {
  final record = createTestDownload('test:c1')
    ..comicId = 'c1'
    ..title = 'Original'
    ..chapters = jsonEncode(_chapters())
    ..detailJson = jsonEncode(_detail());
  if (cover != null) {
    record.cover = ComicImage.fromJson(cover);
  }
  await database.downloads.put(record);
  return record;
}

Future<UnifiedComicDownload> _readRecord() async =>
    (await database.downloads.getAll()).single;

Future<File> _writePng(String path) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(base64Decode(_pngBase64));
  return file;
}

Future<File> _writeZip(String path, Map<String, List<int>> entries) async {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
  }
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(ZipEncoder().encodeBytes(archive));
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory downloadRoot;
  late Directory cacheRoot;

  setUpAll(() async {
    await initRustLib(silent: true);
    await TestDatabaseHelper.setUpTestDatabase();
    downloadRoot = await Directory.systemTemp.createTemp(
      'breeze_edit_downloads_',
    );
    cacheRoot = await Directory.systemTemp.createTemp('breeze_edit_cache_');
    debugDownloadRootPath = downloadRoot.path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => cacheRoot.path);
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    debugDownloadRootPath = null;
    if (await cacheRoot.exists()) {
      await cacheRoot.delete(recursive: true);
    }
    if (await downloadRoot.exists()) {
      await downloadRoot.delete(recursive: true);
    }
    await TestDatabaseHelper.tearDownTestDatabase();
  });

  setUp(() async {
    await database.downloads.removeAll();
    await database.downloadTasks.removeAll();
    await database.histories.removeAll();
    await database.favorites.removeAll();
  });

  test('updateTitle 同时写生效值与 override', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.updateTitle(from: 'test', comicId: 'c1', title: '  New  ');

    final record = await _readRecord();
    expect(record.title, 'New');
    expect(record.titleOverride, 'New');
    final detail = jsonDecode(record.detailJson) as Map;
    expect((detail['comicInfo'] as Map)['title'], 'New');
  });

  test('renameChapter 同步 chapters / eps / 镜像', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.renameChapter(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      name: 'Renamed',
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect((chapters[0] as Map)['name'], 'Renamed');
    final detail = jsonDecode(record.detailJson) as Map;
    expect(((detail['eps'] as List)[0] as Map)['name'], 'Renamed');
    final mirror = (detail['extern'] as Map)['downloadChapters'] as List;
    expect((mirror[0] as Map)['name'], 'Renamed');
  });

  test('addChapter 追加本地空章节', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.addChapter(from: 'test', comicId: 'c1', name: 'New');

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect(chapters.length, 3);
    final added = chapters.last as Map;
    expect(added['id'], startsWith('local:'));
    expect(added['order'], 3);
    expect(added['images'], isEmpty);
    final detail = jsonDecode(record.detailJson) as Map;
    expect((detail['eps'] as List).length, 3);
  });

  test('setChapterVolume 同步 chapters / eps / 镜像', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.setChapterVolume(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      groupTitle: 'v01',
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect((chapters[0] as Map)['groupTitle'], 'v01');
    final detail = jsonDecode(record.detailJson) as Map;
    expect(((detail['eps'] as List)[0] as Map)['groupTitle'], 'v01');
    final mirror = (detail['extern'] as Map)['downloadChapters'] as List;
    expect((mirror[0] as Map)['groupTitle'], 'v01');
  });

  test('importImagesToChapter 复制图片并追加到章节', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_images_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    final first = File(p.join(sourceDir.path, '01.png'));
    final second = File(p.join(sourceDir.path, '02.png'));
    await first.writeAsBytes(base64Decode(_pngBase64));
    await second.writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.importImagesToChapter(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      files: <File>[first, second],
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    final images = (chapters[0] as Map)['images'] as List;
    expect(images.length, 4);
    expect((images[2] as Map)['path'], '01.png');
    expect((images[3] as Map)['path'], '02.png');
    expect((images[2] as Map)['id'], isNotEmpty);
    expect((images[3] as Map)['id'], isNotEmpty);
    expect((images[2] as Map)['id'], isNot((images[3] as Map)['id']));

    final store = DownloadAssetStore(
      from: 'test',
      path: '01.png',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    expect(await store.findCanonicalDownload(), isNotNull);
  });

  test('importChaptersFromPath 从文件夹追加章节', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_chapters_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    for (final name in <String>['chA', 'chB']) {
      final file = File(p.join(sourceDir.path, 'Original', name, '01.png'));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(base64Decode(_pngBase64));
    }

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: p.join(sourceDir.path, 'Original'),
      isDirectory: true,
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect(chapters.length, 4);
    expect((chapters[2] as Map)['name'], 'chA');
    expect((chapters[3] as Map)['name'], 'chB');
    expect((chapters[2] as Map)['groupTitle'], isEmpty);
    final detail = jsonDecode(record.detailJson) as Map;
    expect((detail['eps'] as List).length, 4);
  });

  test('importChaptersFromPath 单章文件夹', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_single_chapter_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    await _writePng(p.join(sourceDir.path, '01.png'));
    await _writePng(p.join(sourceDir.path, '02.png'));

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: sourceDir.path,
      isDirectory: true,
    );

    final chapters = jsonDecode((await _readRecord()).chapters) as List;
    expect(chapters.length, 3);
    final added = chapters.last as Map;
    expect(added['name'], p.basename(sourceDir.path));
    expect(added['groupTitle'], isEmpty);
    expect((added['images'] as List), hasLength(2));
  });

  test('importChaptersFromPath 整个漫画文件夹：多章 + 散图 + 封面', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_whole_comic_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    await _writePng(p.join(sourceDir.path, 'Original', 'cover.png'));
    await _writePng(p.join(sourceDir.path, 'Original', 'loose.png'));
    await _writePng(p.join(sourceDir.path, 'Original', 'ch1', '01.png'));
    await _writePng(p.join(sourceDir.path, 'Original', 'ch2', '01.png'));

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: p.join(sourceDir.path, 'Original'),
      isDirectory: true,
    );

    final chapters = jsonDecode((await _readRecord()).chapters) as List;
    expect(chapters.length, 5);
    final added = chapters.sublist(2).cast<Map>();
    expect(added.map((chapter) => chapter['name']), <String>[
      'ch1',
      'ch2',
      '未分类',
    ]);
    expect(added.every((chapter) => chapter['groupTitle'] == ''), isTrue);
    expect((added[2]['images'] as List).single['path'], 'loose.png');
  });

  test('importChaptersFromPath 分卷文件夹', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_volume_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    await _writePng(p.join(sourceDir.path, 'Original', 'v01', 'ch1', '01.png'));
    await _writePng(p.join(sourceDir.path, 'Original', 'v01', 'ch2', '01.png'));
    await _writePng(p.join(sourceDir.path, 'Original', 'v02', 'ch1', '01.png'));

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: p.join(sourceDir.path, 'Original'),
      isDirectory: true,
    );

    final chapters = jsonDecode((await _readRecord()).chapters) as List;
    expect(chapters.length, 5);
    final added = chapters.sublist(2).cast<Map>();
    expect(
      added.map((chapter) => '${chapter['groupTitle']}/${chapter['name']}'),
      <String>['v01/ch1', 'v01/ch2', 'v02/ch1'],
    );
  });

  test('importChaptersFromPath 单个压缩包', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_archive_chapter_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    final archive = await _writeZip(p.join(sourceDir.path, 'book.cbz'), {
      '01.png': base64Decode(_pngBase64),
      '02.png': base64Decode(_pngBase64),
    });

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: archive.path,
      isDirectory: false,
    );

    final chapters = jsonDecode((await _readRecord()).chapters) as List;
    expect(chapters.length, 3);
    final added = chapters.last as Map;
    expect(added['name'], 'book');
    expect((added['images'] as List), hasLength(2));
  });

  test('importChaptersFromPath 分卷压缩包', () async {
    await _insertRecord();
    final sourceDir = await Directory.systemTemp.createTemp(
      'breeze_edit_volume_archives_',
    );
    addTearDown(() async {
      if (await sourceDir.exists()) {
        await sourceDir.delete(recursive: true);
      }
    });
    await _writeZip(p.join(sourceDir.path, 'v01', 'c001.cbz'), {
      '01.png': base64Decode(_pngBase64),
      '02.png': base64Decode(_pngBase64),
    });
    await _writeZip(p.join(sourceDir.path, 'v01', 'c002.cbz'), {
      '01.png': base64Decode(_pngBase64),
    });

    const service = ComicEditService();
    await service.importChaptersFromPath(
      from: 'test',
      comicId: 'c1',
      sourcePath: p.join(sourceDir.path, 'v01'),
      isDirectory: true,
    );

    final chapters = jsonDecode((await _readRecord()).chapters) as List;
    expect(chapters.length, 4);
    final added = chapters.sublist(2).cast<Map>();
    expect(added.map((chapter) => chapter['name']), <String>['c001', 'c002']);
    expect(added.every((chapter) => chapter['groupTitle'] == 'v01'), isTrue);
  });

  test('reorderImages 只改元数据顺序', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.reorderImages(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      orderedPaths: <String>['p2', 'p1'],
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    final images = (chapters[0] as Map)['images'] as List;
    expect(images.map((image) => (image as Map)['path']).toList(), <String>[
      'p2',
      'p1',
    ]);
  });

  test('reorderChapters 重编号并同步 eps', () async {
    await _insertRecord();

    const service = ComicEditService();
    await service.reorderChapters(
      from: 'test',
      comicId: 'c1',
      orderedChapterIds: <String>['ch2', 'ch1'],
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect((chapters[0] as Map)['logicalKey'], 'ch2');
    expect((chapters[0] as Map)['order'], 1);
    expect((chapters[1] as Map)['order'], 2);
    final detail = jsonDecode(record.detailJson) as Map;
    final eps = detail['eps'] as List;
    expect((eps[0] as Map)['logicalKey'], 'ch2');
    expect((eps[0] as Map)['order'], 1);
  });

  test('deleteImages 删除元数据与文件', () async {
    await _insertRecord();
    final store = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final path = await store.canonicalDownloadPath();
    await File(path).create(recursive: true);
    await File(path).writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.deleteImages(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      imagePaths: <String>['p1'],
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    final images = (chapters[0] as Map)['images'] as List;
    expect(images.length, 1);
    expect((images[0] as Map)['path'], 'p2');
    expect(await File(path).exists(), isFalse);
  });

  test('标题/封面同步到历史与本地收藏', () async {
    await _insertRecord();
    final history = createTestHistory('test:c1')
      ..title = 'Old'
      ..cover = emptyComicImage;
    final favorite = createTestFavorite('test:c1')
      ..title = 'Old'
      ..cover = emptyComicImage;
    await database.histories.put(history);
    await database.favorites.put(favorite);

    final source = File('${downloadRoot.path}/cover_source.png');
    await source.writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.updateTitle(from: 'test', comicId: 'c1', title: 'New');
    await service.updateCover(from: 'test', comicId: 'c1', source: source);

    final record = await _readRecord();
    final updatedHistory = (await database.histories.getAll()).single;
    final updatedFavorite = (await database.favorites.getAll()).single;
    expect(updatedHistory.title, 'New');
    expect(updatedHistory.cover, record.cover);
    expect(updatedFavorite.title, 'New');
    expect(updatedFavorite.cover, record.cover);
  });

  test('updateCoverFromImage 复制章节图片为封面', () async {
    await _insertRecord();
    final imageStore = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final imagePath = await imageStore.canonicalDownloadPath();
    await File(imagePath).create(recursive: true);
    await File(imagePath).writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.updateCoverFromImage(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      imagePath: 'p1',
    );

    final record = await _readRecord();
    final cover = record.cover;
    expect(cover.path, startsWith('cover_'));
    final coverStore = DownloadAssetStore(
      from: 'test',
      path: cover.path,
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: '',
      pictureType: PictureType.cover,
    );
    expect(await coverStore.findCanonicalDownload(), isNotNull);
    expect(await File(imagePath).exists(), isTrue);
  });

  test('有未完成章节任务时禁止编辑', () async {
    await _insertRecord();
    final task = DownloadTask()
      ..comicId = 'c1'
      ..comicName = 'Test'
      ..isCompleted = false
      ..isDownloading = false
      ..status = 'queued';
    task.taskInfo = DownloadTaskJson(
      from: 'test',
      comicId: 'c1',
      comicName: 'Test',
      chapterRef: const DownloadChapterTaskRef(
        chapterId: 'ch1',
        logicalKey: 'ch1',
        title: '第1话',
        order: 1,
      ),
    );
    await database.downloadTasks.put(task);

    const service = ComicEditService();
    expect(await service.hasIncompleteDownload('test', 'c1'), isTrue);
    await expectLater(
      service.updateTitle(from: 'test', comicId: 'c1', title: 'X'),
      throwsA(isA<ComicEditLockedException>()),
    );
  });

  test('updateCover 写本地封面并保留 override', () async {
    await _insertRecord(
      cover: <String, dynamic>{
        'id': 'cover1',
        'url': 'https://example.com/cover.jpg',
        'name': 'cover.jpg',
        'path': 'cover.jpg',
        'extern': <String, dynamic>{'path': 'cover.jpg'},
      },
    );
    final source = File('${downloadRoot.path}/source.png');
    await source.writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.updateCover(from: 'test', comicId: 'c1', source: source);

    final record = await _readRecord();
    final cover = record.cover;
    expect(cover.path, startsWith('cover_'));
    expect(cover.url, '');
    expect(record.coverOverride, isNotNull);
    final detail = jsonDecode(record.detailJson) as Map;
    expect(((detail['comicInfo'] as Map)['cover'] as Map)['path'], cover.path);

    final store = DownloadAssetStore(
      from: 'test',
      path: cover.path,
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: '',
      pictureType: PictureType.cover,
    );
    expect(await store.findCanonicalDownload(), isNotNull);
  });

  test('moveImages 搬文件并更新两章元数据', () async {
    await _insertRecord();
    final sourceStore = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final sourcePath = await sourceStore.canonicalDownloadPath();
    await File(sourcePath).create(recursive: true);
    await File(sourcePath).writeAsBytes(base64Decode(_pngBase64));

    const service = ComicEditService();
    await service.moveImages(
      from: 'test',
      comicId: 'c1',
      sourceChapterId: 'ch1',
      targetChapterId: 'ch2',
      imagePaths: <String>['p1'],
    );

    final record = await _readRecord();
    final chapters = jsonDecode(record.chapters) as List;
    expect(((chapters[0] as Map)['images'] as List).length, 1);
    expect(((chapters[1] as Map)['images'] as List).length, 1);
    expect((((chapters[1] as Map)['images'] as List)[0] as Map)['path'], 'p1');

    expect(await File(sourcePath).exists(), isFalse);
    final targetStore = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's2',
      pictureType: PictureType.page,
    );
    final targetPath = await targetStore.canonicalDownloadPath();
    expect(await File(targetPath).exists(), isTrue);
  });

  test('deleteChapter 同步详情与镜像，保留共享图片与最后一章后的漫画记录', () async {
    final record = await _insertRecord();
    final chapters = _chapters();
    chapters.last
      ..['storageChapterId'] = 's1'
      ..['images'] = <Map<String, dynamic>>[
        Map<String, dynamic>.from((chapters.first['images'] as List).first),
      ];
    record.chapters = jsonEncode(chapters);
    await database.downloads.put(record);

    final sharedStore = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final removedStore = DownloadAssetStore(
      from: 'test',
      path: 'p2',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final shared = await _writePng(await sharedStore.canonicalDownloadPath());
    final removed = await _writePng(await removedStore.canonicalDownloadPath());

    const service = ComicEditService();
    await service.deleteChapter(from: 'test', comicId: 'c1', chapterId: 'ch1');

    var doc = service.loadDocument(await _readRecord());
    expect(doc.chapterMaps.single['logicalKey'], 'ch2');
    expect(doc.eps.single['logicalKey'], 'ch2');
    expect(doc.detail['extern']['downloadChapters'], doc.chapterMaps);
    expect(await shared.exists(), isTrue);
    expect(await removed.exists(), isFalse);

    await service.deleteChapter(from: 'test', comicId: 'c1', chapterId: 'ch2');
    doc = service.loadDocument(await _readRecord());
    expect(doc.chapterMaps, isEmpty);
    expect(doc.eps, isEmpty);
    expect(doc.title, 'Original');
    expect(await shared.exists(), isFalse);
  });

  test('同目录两章已有同名图片，moveImages 生成独立路径且不覆盖原文件', () async {
    final record = await _insertRecord();
    final chapters = _chapters();
    for (final chapter in chapters) {
      chapter['storageChapterId'] = 's1';
      chapter['images'] = <Map<String, dynamic>>[
        <String, dynamic>{'path': 'shared-move.png'},
      ];
    }
    record.chapters = jsonEncode(chapters);
    await database.downloads.put(record);

    final originalStore = DownloadAssetStore(
      from: 'test',
      path: 'shared-move.png',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final original = await _writePng(
      await originalStore.canonicalDownloadPath(),
    );

    const service = ComicEditService();
    await service.moveImages(
      from: 'test',
      comicId: 'c1',
      sourceChapterId: 'ch1',
      targetChapterId: 'ch2',
      imagePaths: <String>['shared-move.png'],
    );

    final saved =
        (jsonDecode((await _readRecord()).chapters) as List).last as Map;
    final paths = [
      for (final image in saved['images'] as List) (image as Map)['path'],
    ];
    expect(paths, <String>['shared-move.png', 'shared-move_2.png']);

    final duplicateStore = DownloadAssetStore(
      from: 'test',
      path: 'shared-move_2.png',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final duplicate = File(await duplicateStore.canonicalDownloadPath());
    expect(await original.exists(), isTrue);
    expect(await duplicate.exists(), isTrue);
    expect(await duplicate.readAsBytes(), await original.readAsBytes());
  });

  test('deleteImages 保留同目录其他章节仍在引用的图片文件', () async {
    final record = await _insertRecord();
    final chapters = _chapters();
    chapters.last
      ..['storageChapterId'] = 's1'
      ..['images'] = <Map<String, dynamic>>[
        <String, dynamic>{'path': 'p1'},
      ];
    record.chapters = jsonEncode(chapters);
    await database.downloads.put(record);

    final sharedStore = DownloadAssetStore(
      from: 'test',
      path: 'p1',
      cartoonId: 'c1',
      chapterId: '',
      storageChapterId: 's1',
      pictureType: PictureType.page,
    );
    final shared = await _writePng(await sharedStore.canonicalDownloadPath());

    const service = ComicEditService();
    await service.deleteImages(
      from: 'test',
      comicId: 'c1',
      chapterId: 'ch1',
      imagePaths: <String>['p1'],
    );

    expect(await shared.exists(), isTrue);
  });
}
