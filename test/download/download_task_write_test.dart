import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/comic_download_task.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

import '../test_helper.dart';

DownloadTaskJson _payload({required int completed}) {
  return DownloadTaskJson(
    from: 'plugin-a',
    comicId: 'comic-1',
    comicName: '测试漫画',
    chapterRef: const DownloadChapterTaskRef(
      chapterId: 'chapter-1',
      logicalKey: 'logical-1',
      title: '第 1 话',
      order: 1,
    ),
    stateCode: 'running',
    phaseCode: 'downloadingChapter',
    completedImages: completed,
    totalImages: 3,
    imagePaths: List<String>.generate(completed, (i) => 'img/$i.jpg'),
  );
}

void main() {
  const repository = DownloadTaskRepository();

  setUp(TestDatabaseHelper.setUpTestDatabase);
  tearDown(TestDatabaseHelper.tearDownTestDatabase);

  test('重新下载同一章时跳过缓存中的已完成任务', () async {
    final payload = _payload(completed: 3);
    final doneId = await repository.putPayload(
      DownloadTask(),
      payload.copyWith(stateCode: 'completed'),
      isCompleted: true,
    );

    // 模拟后台新建任务，前台仍缓存着旧任务的 ID。
    final active = DownloadTask()
      ..comicId = payload.comicId
      ..comicName = payload.comicName
      ..taskInfo = _payload(completed: 0);
    final activeId = await database.downloadTasks.put(active);
    final found = await repository.findByTaskKey(
      payload.taskKey,
      incompleteOnly: true,
    );
    expect(found?.id, activeId);
    expect((await database.downloadTasks.listCompleted()).single.id, doneId);
  });

  test('保留下载历史开启时标记完成并清空 imagePaths，关闭时直接删除记录', () async {
    final payload = _payload(completed: 3);
    final keptId = await repository.putPayload(
      DownloadTask(),
      payload,
      isDownloading: true,
      isCompleted: false,
    );

    await finalizeCompletedDownloadTask(
      taskId: keptId,
      taskKey: payload.taskKey,
      completedImages: 3,
      totalImages: 3,
      keepDownloadHistory: true,
    );

    final kept = await database.downloadTasks.getById(keptId);
    expect(kept, isNotNull);
    expect(kept!.isCompleted, isTrue);
    expect(kept.isDownloading, isFalse);
    expect(kept.taskInfo?.stateCode, 'completed');
    expect(kept.taskInfo?.phaseCode, 'completed');
    expect(kept.taskInfo?.imagePaths, isEmpty);

    // 关闭保留历史后完成同一章节的新任务：只删除新任务，不影响已有记录（由主动清理或后续统一清理）
    final droppedId = await repository.putPayload(
      DownloadTask(),
      _payload(completed: 2),
      isDownloading: true,
      isCompleted: false,
    );
    await finalizeCompletedDownloadTask(
      taskId: droppedId,
      taskKey: payload.taskKey,
      completedImages: 3,
      totalImages: 3,
      keepDownloadHistory: false,
    );
    expect(await database.downloadTasks.getById(droppedId), isNull);
    expect(await database.downloadTasks.getById(keptId), isNotNull);
  });

  test('clearCompletedTasks 只清理已完成记录，不误删取消中或未完成任务', () async {
    final completedId = await repository.putPayload(
      DownloadTask(),
      _payload(completed: 3)
          .copyWith(stateCode: 'completed', phaseCode: 'completed'),
      isCompleted: true,
    );
    final cancellingId = await repository.putPayload(
      DownloadTask(),
      _payload(completed: 1)
          .copyWith(stateCode: 'running', phaseCode: 'downloadingChapter'),
      isCompleted: true,
      isDownloading: false,
      status: '取消中...',
    );
    final activeId = await repository.putPayload(
      DownloadTask(),
      _payload(completed: 1),
      isCompleted: false,
      isDownloading: true,
    );

    await DownloadQueueManager.instance.clearCompletedTasks();

    expect(await database.downloadTasks.getById(completedId), isNull);
    expect(await database.downloadTasks.getById(cancellingId), isNotNull);
    expect(await database.downloadTasks.getById(activeId), isNotNull);
  });

  test('高频后台写合并为最后一次 payload，只改状态的写不丢 payload', () async {
    final payload = _payload(completed: 1);
    final task = DownloadTask()
      ..comicId = payload.comicId
      ..comicName = payload.comicName
      ..isCompleted = false
      ..isDownloading = true
      ..status = 'running';
    final id = await repository.putPayload(task, payload);
    final taskKey = payload.taskKey;

    // 连续三次写：前两次带 payload，最后一次只改状态。合并后应保留最新
    // payload（completed=2）和最新状态，且不覆盖 isDownloading 等未传字段。
    await repository.putTaskWriteBackground(
      taskKey: taskKey,
      taskId: id,
      status: 'progress-1',
      payload: _payload(completed: 1),
    );
    await repository.putTaskWriteBackground(
      taskKey: taskKey,
      taskId: id,
      status: 'progress-2',
      payload: _payload(completed: 2),
    );
    await repository.putTaskWriteBackground(
      taskKey: taskKey,
      taskId: id,
      status: 'status-only',
    );
    await repository.flushTaskWrites(taskKey);

    final stored = (await database.downloadTasks.getById(id))!;
    expect(stored.status, 'status-only');
    expect(stored.isDownloading, isTrue);
    expect(stored.isCompleted, isFalse);

    final restored = repository.readPayload(stored)!;
    expect(restored.completedImages, 2);
    expect(restored.totalImages, 3);
    expect(restored.imagePaths, ['img/0.jpg', 'img/1.jpg']);
    expect(restored.taskKey, taskKey);

    // 章节任务只能靠 payload 里的 taskKey 命中；读库丢 payload 会让进度写
    // 全部静默 no-op（updateCheckpoint 直接 return）。
    final byKey = await repository.findByTaskKey(taskKey);
    expect(byKey?.id, id);
  });
}
