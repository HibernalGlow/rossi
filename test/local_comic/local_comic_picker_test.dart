import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/page/bookshelf/method/local_comic_picker.dart';

final class _FakeLocalComicPickerDelegate implements LocalComicPickerDelegate {
  _FakeLocalComicPickerDelegate({
    this.onPickArchive,
    this.onPickDirectory,
    this.onPickImages,
  });

  final Future<LocalComicPickResult?> Function(LocalComicPickRequest request)?
  onPickArchive;
  final Future<LocalComicPickResult?> Function(LocalComicPickRequest request)?
  onPickDirectory;
  final Future<LocalComicImagePickResult?> Function(
    LocalComicPickRequest request,
  )?
  onPickImages;

  final List<LocalComicPickRequest> requests = <LocalComicPickRequest>[];

  @override
  Future<LocalComicPickResult?> pickArchive(
    LocalComicPickRequest request,
  ) async {
    requests.add(request);
    return onPickArchive?.call(request);
  }

  @override
  Future<LocalComicPickResult?> pickDirectory(
    LocalComicPickRequest request,
  ) async {
    requests.add(request);
    return onPickDirectory?.call(request);
  }

  @override
  Future<LocalComicImagePickResult?> pickImages(
    LocalComicPickRequest request,
  ) async {
    requests.add(request);
    return onPickImages?.call(request);
  }
}

void main() {
  late Directory tempRoot;

  setUp(() async {
    localComicImportMetrics.reset();
    LocalComicPickerRegistry.instance.delegate = null;
    tempRoot = await Directory.systemTemp.createTemp('rossi_picker_test_');
  });

  tearDown(() async {
    LocalComicPickerRegistry.instance.delegate = null;
    localComicImportMetrics.reset();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('归档筛选按调用方能力取交集，非法扩展名拒绝并清理缓存目录', () async {
    expect(
      resolveArchiveExtensions(const ['.CBZ', 'zip', 'exe']),
      <String>['cbz', 'zip'],
    );

    final cacheDir = await Directory(p.join(tempRoot.path, 'bad_pick')).create();
    final delegate = _FakeLocalComicPickerDelegate(
      onPickArchive: (request) async => LocalComicPickResult(
        path: p.join(cacheDir.path, 'notes.txt'),
        isDirectory: false,
        cleanupRoot: cacheDir.path,
      ),
    );
    LocalComicPickerRegistry.instance.delegate = delegate;

    final result = await pickLocalComicArchive(
      allowedExtensions: const ['cbz', 'zip'],
    );
    expect(result, isNull);
    expect(delegate.requests.single.allowedExtensions, <String>['cbz', 'zip']);
    expect(await cacheDir.exists(), isFalse);
    expect(localComicImportMetrics.browseCount, 1);
    expect(localComicImportMetrics.confirmSelectionCount, 0);
    expect(localComicImportMetrics.commitImportCount, 0);
  });

  test('取消选择无副作用：只记浏览，不计确认与提交', () async {
    final delegate = _FakeLocalComicPickerDelegate(
      onPickArchive: (_) async => null,
      onPickDirectory: (_) async => null,
      onPickImages: (_) async => null,
    );
    LocalComicPickerRegistry.instance.delegate = delegate;

    expect(await pickLocalComicArchive(), isNull);
    expect(await pickLocalComicDirectory(), isNull);
    expect(await pickLocalComicImages(targetChapterId: 'ch-1'), isNull);

    expect(localComicImportMetrics.browseCount, 3);
    expect(localComicImportMetrics.confirmSelectionCount, 0);
    expect(localComicImportMetrics.commitImportCount, 0);
  });

  test('指定章节多图导入：严格保持选中顺序、去重、过滤非法格式并遵守数量上限', () async {
    final cacheDir = await Directory(p.join(tempRoot.path, 'img_cache')).create();
    final delegate = _FakeLocalComicPickerDelegate(
      onPickImages: (request) async => LocalComicImagePickResult(
        targetChapterId: request.targetChapterId,
        cleanupRoot: cacheDir.path,
        paths: const [
          '/tmp/03.png',
          '/tmp/skip.pdf',
          '/tmp/01.JPG',
          '/tmp/03.png',
          '/tmp/02.webp',
          '/tmp/04.gif',
        ],
      ),
    );
    LocalComicPickerRegistry.instance.delegate = delegate;

    final result = await pickLocalComicImages(
      targetChapterId: 'chapter-42',
      maxCount: 3,
    );
    expect(result, isNotNull);
    expect(result!.targetChapterId, 'chapter-42');
    expect(result.paths, <String>[
      '/tmp/03.png',
      '/tmp/01.JPG',
      '/tmp/02.webp',
    ]);
    expect(localComicImportMetrics.browseCount, 1);
    expect(localComicImportMetrics.confirmSelectionCount, 1);
    expect(localComicImportMetrics.commitImportCount, 0);

    await cleanupLocalComicPickCache(result.cleanupRoot);
    expect(await cacheDir.exists(), isFalse);
  });

  test('重复点击保护：选择进行中忽略第二次并发请求，仅产生单次导入', () async {
    final gate = Completer<LocalComicPickResult?>();
    final delegate = _FakeLocalComicPickerDelegate(
      onPickArchive: (_) => gate.future,
    );
    LocalComicPickerRegistry.instance.delegate = delegate;

    final first = pickLocalComicArchive();
    final second = await pickLocalComicArchive();
    expect(second, isNull);
    expect(delegate.requests, hasLength(1));

    gate.complete(
      const LocalComicPickResult(path: '/books/vol1.cbz', isDirectory: false),
    );
    final resolved = await first;
    expect(resolved?.path, '/books/vol1.cbz');
    expect(localComicImportMetrics.browseCount, 1);
    expect(localComicImportMetrics.confirmSelectionCount, 1);
  });

  test('目录选择透传 SAF 授权元数据，非法非目录结果清理缓存并返回 null', () async {
    final badCache = await Directory(p.join(tempRoot.path, 'bad_dir')).create();
    var call = 0;
    final delegate = _FakeLocalComicPickerDelegate(
      onPickDirectory: (_) async {
        call++;
        if (call == 1) {
          return LocalComicPickResult(
            path: '/books/not_a_dir.cbz',
            isDirectory: false,
            cleanupRoot: badCache.path,
          );
        }
        return const LocalComicPickResult(
          path: '/cache/copied_dir',
          isDirectory: true,
          treeUri: 'content://com.android.externalstorage.documents/tree/primary%3ABooks',
          permissionOk: true,
        );
      },
    );
    LocalComicPickerRegistry.instance.delegate = delegate;

    expect(await pickLocalComicDirectory(), isNull);
    expect(await badCache.exists(), isFalse);

    final ok = await pickLocalComicDirectory();
    expect(ok, isNotNull);
    expect(ok!.isDirectory, isTrue);
    expect(ok.treeUri, startsWith('content://'));
    expect(ok.permissionOk, isTrue);
    expect(localComicImportMetrics.browseCount, 2);
    expect(localComicImportMetrics.confirmSelectionCount, 1);
  });
}
