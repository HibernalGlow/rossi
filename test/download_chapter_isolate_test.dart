import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_read/method/get_local_info.dart';
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/util/async/worker_pool.dart';

import 'support/comic_fixtures.dart';
import 'test_helper.dart';

UnifiedComicDownload _buildDownloadRecord({
  required String source,
  required String comicId,
  required List<Map<String, dynamic>> chapters,
  Map<String, dynamic>? detailJson,
}) {
  final now = DateTime.now().toUtc();
  final resolvedDetail =
      detailJson ??
      <String, dynamic>{
        'comicInfo': {
          'id': comicId,
          'title': 'Test Title',
          'titleMeta': const <dynamic>[],
          'creator': {
            'id': 'c1',
            'name': 'Author',
            'avatar': {'id': '', 'url': '', 'name': ''},
          },
          'description': 'desc',
          'cover': {'id': '', 'url': '', 'name': ''},
          'metadata': const <dynamic>[],
        },
        'eps': chapters
            .map((c) => {'id': c['id'], 'name': c['name'], 'order': c['order']})
            .toList(),
        'recommend': const <dynamic>[],
        'extern': const <String, dynamic>{},
      };

  return UnifiedComicDownload(
    uniqueKey: '$source:$comicId',
    source: source,
    comicId: comicId,
    title: 'Test Title',
    description: 'desc',
    cover: emptyComicImage,
    creator: emptyComicCreator,
    titleMeta: emptyComicTitleMeta,
    metadata: emptyComicMetadata,
    totalViews: 0,
    totalLikes: 0,
    totalComments: 0,
    isFavourite: false,
    isLiked: false,
    allowComment: false,
    allowLike: false,
    allowFavorite: false,
    allowDownload: false,
    chapters: jsonEncode(chapters),
    detailJson: jsonEncode(resolvedDetail),
    storageRoot: '',
    createdAt: now,
    updatedAt: now,
    downloadedAt: now,
    deleted: false,
    schemaVersion: 2,
  );
}

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  test('lookupDownloadedChapter 在 worker isolate 匹配章节与可选记录', () async {
    await database.downloads.put(
      _buildDownloadRecord(
        source: 'test_src',
        comicId: 'c100',
        chapters: [
          {
            'id': 'ch-1',
            'name': '第1话',
            'order': 1,
            'requestId': 'req-1',
            'images': [
              {'id': 'img-1', 'name': '01.jpg', 'path': '/tmp/01.jpg'},
            ],
          },
          {
            'id': 'ch-2',
            'name': '第2话',
            'order': 2,
            'requestId': 'req-2',
            'images': [
              {'id': 'img-2', 'name': '02.jpg', 'path': '/tmp/02.jpg'},
            ],
          },
        ],
      ),
    );

    const repo = DownloadTaskRepository();
    final lookup = await repo.lookupDownloadedChapter(
      from: 'test_src',
      comicId: 'c100',
      chapterKeys: const ['req-2'],
      includeRecord: true,
    );

    expect(lookup.chapterCount, 2);
    expect(lookup.chapter?.id, 'ch-2');
    expect(lookup.chapter?.images.single.path, '/tmp/02.jpg');
    expect(lookup.record?.uniqueKey, 'test_src:c100');
  });

  test('getPluginInfoFromLocal 在后台 isolate 解析章节图片列表', () async {
    await database.downloads.put(
      _buildDownloadRecord(
        source: 'test_src',
        comicId: 'c200',
        chapters: [
          {
            'id': 'ch-1',
            'name': '第一话',
            'order': 1,
            'images': [
              {
                'id': 'p1',
                'name': '001.webp',
                'path': '/tmp/c200/001.webp',
                'url': 'https://example.com/1',
              },
              {
                'id': 'p2',
                'name': '002.webp',
                'path': '/tmp/c200/002.webp',
                'url': 'https://example.com/2',
              },
            ],
          },
        ],
      ),
    );

    final epInfo = await getPluginInfoFromLocal('test_src', 'c200', 1);
    expect(epInfo.epId, 'ch-1');
    expect(epInfo.epName, '第一话');
    expect(epInfo.docs.length, 2);
    expect(epInfo.docs.first.path, '/tmp/c200/001.webp');
    expect(epInfo.docs.last.id, 'p2');
  });

  test(
    'release 分支 compute 可通过 Store.fromReference 跨 isolate 读取并正常释放',
    () async {
      await database.downloads.put(
        _buildDownloadRecord(
          source: 'test_src',
          comicId: 'c300',
          chapters: [
            {
              'id': 'ch-1',
              'name': '首话',
              'order': 1,
              'images': [
                {'id': 'p1', 'name': '001.png', 'path': '/tmp/c300/001.png'},
              ],
            },
          ],
        ),
      );

      final result = await runInIsolateSpawned(
        readDownloadedComicInfoInWorker,
        DownloadComicInfoTask(
          handle: database.db.handle,
          downloadKey: 'test_src:c300',
        ),
      );

      expect(result.record?.comicId, 'c300');
      expect(result.info?.comicInfo.title, 'Test Title');
      expect(result.info?.eps.single.id, 'ch-1');
    },
  );
}
