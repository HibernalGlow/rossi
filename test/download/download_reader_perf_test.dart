import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/download/reader_activity_gate.dart';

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
    ReaderActivityGate.instance.reset();
  });

  tearDown(() async {
    ReaderActivityGate.instance.reset();
    await TestDatabaseHelper.tearDownTestDatabase();
  });

  test('addTasks 批量入队自动去重且保留单事务语义', () async {
    final tasks = [
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterId: 'ch-1',
        order: 1,
      ),
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterId: 'ch-2',
        order: 2,
      ),
      // 重复章节应被去重。
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterId: 'ch-1',
        order: 1,
      ),
    ];

    await DownloadQueueManager.instance.addTasks(tasks);
    final stored = await database.downloadTasks.listIncomplete();
    expect(stored.length, 2);

    // 再次批量提交包含已存在与新增章节时，只插入新增章节。
    await DownloadQueueManager.instance.addTasks([
      tasks[0],
      _taskJson(
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterId: 'ch-3',
        order: 3,
      ),
    ]);
    final after = await database.downloadTasks.listIncomplete();
    expect(after.length, 3);
  });

  test('watchIncompleteByComicId 只推送目标漫画的未完成任务', () async {
    await database.downloadTasks.putMany([
      DownloadTask()
        ..comicId = 'comic-target'
        ..comicName = '目标漫画'
        ..isCompleted = false
        ..isDownloading = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'plugin-a',
          comicId: 'comic-target',
          comicName: '目标漫画',
          chapterId: 'ch-1',
          order: 1,
        ),
      DownloadTask()
        ..comicId = 'comic-other'
        ..comicName = '其他漫画'
        ..isCompleted = false
        ..isDownloading = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'plugin-a',
          comicId: 'comic-other',
          comicName: '其他漫画',
          chapterId: 'ch-1',
          order: 1,
        ),
    ]);

    final first = await database.downloadTasks
        .watchIncompleteByComicId('comic-target')
        .first;
    expect(first.length, 1);
    expect(first.single.comicId, 'comic-target');
  });

  test('ReaderActivityGate 在阅读期降并发并在滚动停止后立即恢复', () async {
    final gate = ReaderActivityGate.instance;
    expect(gate.isReaderActive, isFalse);
    expect(gate.effectiveDownloadConcurrency(5), 5);

    gate.enterReader();
    expect(gate.isReaderActive, isTrue);
    expect(gate.effectiveDownloadConcurrency(5), 1);

    gate.setScrolling(true);
    expect(gate.isScrolling, isTrue);

    var resumed = false;
    final yieldFuture = gate
        .yieldIfScrolling(maxWait: const Duration(seconds: 2))
        .then((_) => resumed = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(resumed, isFalse);

    gate.setScrolling(false);
    await yieldFuture;
    expect(resumed, isTrue);

    gate.exitReader();
    expect(gate.isReaderActive, isFalse);
    expect(gate.effectiveDownloadConcurrency(5), 5);
  });
}
