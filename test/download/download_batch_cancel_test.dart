import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

import '../test_helper.dart';

DownloadTaskJson _taskJson({
  required String from,
  required String comicId,
  required String comicName,
  required String chapterId,
  required int order,
  String stateCode = 'queued',
}) {
  return DownloadTaskJson(
    from: from,
    comicId: comicId,
    comicName: comicName,
    chapterRef: DownloadChapterTaskRef(
      chapterId: chapterId,
      logicalKey: chapterId,
      requestId: chapterId,
      title: '第 $order 话',
      order: order,
    ),
    stateCode: stateCode,
  );
}

void main() {
  setUp(() async {
    await TestDatabaseHelper.setUpTestDatabase();
  });

  tearDown(() async {
    await TestDatabaseHelper.tearDownTestDatabase();
  });

  test('首章未落库（UnifiedComicDownload 不存在）时 cancelChapter 仍能正常取消本地任务', () async {
    final task = _taskJson(
      from: 'plugin-a',
      comicId: 'comic-new',
      comicName: '新漫画',
      chapterId: 'ch-1',
      order: 1,
    );
    await DownloadQueueManager.instance.addTask(task);
    expect(await database.downloads.getByKey('plugin-a:comic-new'), isNull);
    expect((await database.downloadTasks.listIncomplete()).length, 1);

    await DownloadServiceManager.instance.cancelChapter(
      from: 'plugin-a',
      comicId: 'comic-new',
      chapterKey: 'ch-1',
    );
    expect(await database.downloadTasks.listIncomplete(), isEmpty);
  });

  test('cancelChapters 批量取消同一本漫画下的多个选中章节', () async {
    await DownloadQueueManager.instance.addTasks([
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterId: 'ch-1',
        order: 1,
      ),
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterId: 'ch-2',
        order: 2,
      ),
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterId: 'ch-3',
        order: 3,
      ),
    ]);

    final cancelled = await DownloadServiceManager.instance.cancelChapters(
      from: 'plugin-a',
      comicId: 'comic-1',
      chapterKeys: const <String>['ch-1', 'ch-3'],
    );
    expect(cancelled, 2);

    final remaining = await database.downloadTasks.listIncomplete();
    expect(remaining.length, 1);
    expect(remaining.single.taskInfo?.chapterRef.chapterId, 'ch-2');
  });

  test('cancelComicTasks 取消整本漫画任务，不影响其他漫画', () async {
    final downloadingPayload = _taskJson(
      from: 'plugin-a',
      comicId: 'comic-1',
      comicName: '漫画一',
      chapterId: 'ch-1',
      order: 1,
      stateCode: 'running',
    );
    prepareDownloadCancelSignal(downloadingPayload.taskKey);

    await database.downloadTasks.putMany([
      DownloadTask()
        ..comicId = 'comic-1'
        ..comicName = '漫画一'
        ..isDownloading = true
        ..isCompleted = false
        ..status = '下载中'
        ..taskInfo = downloadingPayload,
      DownloadTask()
        ..comicId = 'comic-1'
        ..comicName = '漫画一'
        ..isDownloading = false
        ..isCompleted = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'plugin-a',
          comicId: 'comic-1',
          comicName: '漫画一',
          chapterId: 'ch-2',
          order: 2,
        ),
      DownloadTask()
        ..comicId = 'comic-2'
        ..comicName = '漫画二'
        ..isDownloading = false
        ..isCompleted = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'plugin-a',
          comicId: 'comic-2',
          comicName: '漫画二',
          chapterId: 'ch-1',
          order: 1,
        ),
    ]);

    final cancelled = await DownloadServiceManager.instance
        .cancelComicDownloads(from: 'plugin-a', comicId: 'comic-1');
    expect(cancelled, 2);
    expect(isDownloadCancelSignaled(downloadingPayload.taskKey), isTrue);
    clearDownloadCancelSignal(downloadingPayload.taskKey);

    final remainingIncomplete = await database.downloadTasks.listIncomplete();
    expect(remainingIncomplete.length, 1);
    expect(remainingIncomplete.single.comicId, 'comic-2');
  });

  test('cancelAllTasks 取消全部排队与下载中任务', () async {
    final activePayload = _taskJson(
      from: 'plugin-a',
      comicId: 'comic-1',
      comicName: '漫画一',
      chapterId: 'ch-1',
      order: 1,
      stateCode: 'running',
    );
    prepareDownloadCancelSignal(activePayload.taskKey);

    await database.downloadTasks.putMany([
      DownloadTask()
        ..comicId = 'comic-1'
        ..comicName = '漫画一'
        ..isDownloading = true
        ..isCompleted = false
        ..status = '下载中'
        ..taskInfo = activePayload,
      DownloadTask()
        ..comicId = 'comic-2'
        ..comicName = '漫画二'
        ..isDownloading = false
        ..isCompleted = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'plugin-a',
          comicId: 'comic-2',
          comicName: '漫画二',
          chapterId: 'ch-1',
          order: 1,
        ),
      DownloadTask()
        ..comicId = 'comic-3'
        ..comicName = '漫画三'
        ..isDownloading = false
        ..isCompleted = false
        ..status = '下载失败'
        ..taskInfo = _taskJson(
          from: 'plugin-b',
          comicId: 'comic-3',
          comicName: '漫画三',
          chapterId: 'ch-1',
          order: 1,
          stateCode: 'failed',
        ),
    ]);

    final cancelled = await DownloadServiceManager.instance.cancelAllTasks();
    expect(cancelled, 3);
    expect(isDownloadCancelSignaled(activePayload.taskKey), isTrue);
    clearDownloadCancelSignal(activePayload.taskKey);
    expect(await database.downloadTasks.listIncomplete(), isEmpty);
  });
}
