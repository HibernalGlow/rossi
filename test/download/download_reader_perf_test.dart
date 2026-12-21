import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/widgets/episode_download_controller.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/download/reader_activity_gate.dart';
import 'package:zephyr/service/reader/reader_history_service.dart';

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

  test('ReaderHistoryService.stop 在周期写库进行中仍补写最终页码', () async {
    final service = ReaderHistoryService.instance;
    await service.loadHistory(
      source: 'test_plugin',
      comicId: 'hist-stop-flush',
      comicInfo: {
        'comicInfo': {
          'id': 'hist-stop-flush',
          'title': '测试历史补写',
          'titleMeta': const [],
          'description': '',
          'cover': {'id': '', 'url': '', 'name': ''},
          'metadata': const [],
        },
      },
    );
    service.markLoaded();

    var currentPage = 3;
    service.startPeriodicSave(
      () => HistorySnapshot(
        pageIndex: currentPage,
        chapterOrder: 1,
        epInfo: NormalComicEpInfo(epId: 'ep-1', epName: '第1话'),
      ),
    );

    // 等首个 500ms 周期触发写入。
    await Future<void>.delayed(const Duration(milliseconds: 580));
    // 立即翻页并调用 stop()，即使上一轮 write 仍在 worker 中也应补写最终页码。
    currentPage = 9;
    service.stop();

    UnifiedComicHistory? persisted;
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      persisted = await database.histories.getByKey(
        'test_plugin:hist-stop-flush',
      );
      if (persisted?.pageIndex == 9) break;
    }
    expect(persisted, isNotNull);
    expect(persisted!.pageIndex, 9);
  });

  test('EpisodeDownloadController 暂停后忽略滞后初始化结果，恢复时拉取最新状态', () async {
    await database.downloadTasks.put(
      DownloadTask()
        ..comicId = 'pause-comic'
        ..comicName = '暂停测试漫画'
        ..isCompleted = false
        ..isDownloading = false
        ..status = '等待中'
        ..taskInfo = _taskJson(
          from: 'test_plugin',
          comicId: 'pause-comic',
          comicName: '暂停测试漫画',
          chapterId: 'ep-1',
          order: 1,
        ),
    );

    final controller = EpisodeDownloadController();
    addTearDown(controller.dispose);

    controller.attach(
      from: 'test_plugin',
      comicId: 'pause-comic',
      comicTitle: '暂停测试漫画',
      allowDownload: true,
    );
    // 立即进入后台暂停：滞后的 _loadInitial 不应把旧快照推进 statusCubit。
    controller.pause();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(controller.statusCubit.state.taskSnaps, isEmpty);

    // 恢复后应主动拉取最新任务快照。
    controller.resume();
    for (var i = 0; i < 30; i++) {
      if (controller.statusCubit.state.taskSnaps.isNotEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    expect(controller.statusCubit.state.taskSnaps.containsKey('ep-1'), isTrue);
  });
}
