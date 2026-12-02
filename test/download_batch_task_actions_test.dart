import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

import 'test_helper.dart';

const _repo = DownloadTaskRepository();

/// 造一行单章节下载任务，形状与库里真实行一致（payload 直接写进 dbTaskInfoStr）。
DownloadTask _row({
  required String chapterKey,
  required String stateCode,
  required bool isCompleted,
  bool isDownloading = false,
  int completedImages = 0,
  int totalImages = 0,
}) {
  final payload = DownloadTaskJson(
    from: 'plugin_a',
    comicId: 'comic_1',
    comicName: '测试漫画',
    chapterRef: DownloadChapterTaskRef(
      chapterId: chapterKey,
      logicalKey: chapterKey,
      title: chapterKey,
    ),
    stateCode: stateCode,
    completedImages: completedImages,
    totalImages: totalImages,
  );
  return DownloadTask()
    ..comicId = payload.comicId
    ..comicName = payload.comicName
    ..status = stateCode
    ..isCompleted = isCompleted
    ..isDownloading = isDownloading
    ..taskInfo = payload;
}

String? _stateCodeOf(DownloadTask task) => _repo.readPayload(task)?.stateCode;

/// 这些用例会真的唤起队列；等它彻底停下，避免后台收尾与下一段断言/关库抢同一批行。
Future<void> _waitForQueueIdle() async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DownloadQueueManager.instance.isProcessing) {
    if (DateTime.now().isAfter(deadline)) {
      fail('下载队列 5 秒内没有收尾');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  // 这些用例会走到提示条（要 `WidgetsBinding.instance`），先把 binding 建起来。
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  setUp(() async {
    // 置顶顺序那一份存在 SharedPreferences 里（`DownloadTaskPinStore`）。
    SharedPreferences.setMockInitialValues({});
    // 上一条用例触发的下载仍可能在后台跑；它会在收尾时写库/删行，
    // 与这里的清库和断言抢同一批行。等它彻底停下再开始。
    await _waitForQueueIdle();
    await database.downloadTasks.removeAll();
  });
  tearDown(_waitForQueueIdle);

  group('下载任务批量操作', () {
    test('全部暂停把没暂停的都落进暂停态，已暂停的不动', () async {
      await database.downloadTasks.putMany([
        _row(chapterKey: 'queued', stateCode: 'queued', isCompleted: false),
        _row(chapterKey: 'failed', stateCode: 'failed', isCompleted: false),
        _row(
          chapterKey: 'paused',
          stateCode: 'paused',
          isCompleted: false,
          isDownloading: false,
        ),
      ]);

      expect(await DownloadQueueManager.instance.pauseAllTasks(), 2);

      final byKey = {
        for (final task in await database.downloadTasks.getAll())
          _repo.readPayload(task)?.chapterRef.logicalKey: _stateCodeOf(task),
      };
      expect(byKey, {
        'queued': 'paused',
        'failed': 'paused',
        'paused': 'paused',
      });
      // 暂停是断点保留，不是取消：行必须还在队列里。
      expect(
        (await database.downloadTasks.getAll()).map((task) => task.isCompleted),
        everyElement(isFalse),
      );
    });

    test('全部取消摘掉排队与暂停的行，已完成的历史行不受影响', () async {
      await database.downloadTasks.putMany([
        _row(chapterKey: 'queued', stateCode: 'queued', isCompleted: false),
        _row(chapterKey: 'paused', stateCode: 'paused', isCompleted: false),
        _row(chapterKey: 'done', stateCode: 'completed', isCompleted: true),
      ]);

      expect(await DownloadQueueManager.instance.cancelAllTasks(), 2);

      final left = await database.downloadTasks.getAll();
      expect(
        left.map((task) => _repo.readPayload(task)?.chapterRef.logicalKey),
        ['done'],
      );
    });

    test('全部开始只作用于暂停态的行，失败行仍等「重试」', () async {
      await database.downloadTasks.putMany([
        _row(chapterKey: 'paused', stateCode: 'paused', isCompleted: false),
        _row(chapterKey: 'failed', stateCode: 'failed', isCompleted: false),
      ]);

      expect(await DownloadQueueManager.instance.resumeAllTasks(), 1);

      Future<String?> codeOf(String logicalKey) async {
        final task = (await database.downloadTasks.getAll()).firstWhere(
          (task) =>
              _repo.readPayload(task)?.chapterRef.logicalKey == logicalKey,
        );
        return _stateCodeOf(task);
      }

      // 放回队列后调度器会立刻认领它，这里只断言「不再是暂停态」。
      expect(await codeOf('paused'), isNot('paused'));
      expect(await codeOf('failed'), 'failed');
    });

    test('重试失败项只重排队失败那一行，暂停行留在原地（阴性对照）', () async {
      await database.downloadTasks.putMany([
        _row(
          chapterKey: 'failed',
          stateCode: 'failed',
          isCompleted: false,
          completedImages: 7,
          totalImages: 20,
        ),
        _row(
          chapterKey: 'paused',
          stateCode: 'paused',
          isCompleted: false,
          completedImages: 5,
          totalImages: 20,
        ),
      ]);

      expect(await DownloadQueueManager.instance.retryAllFailedTasks(), 1);

      Future<DownloadTask> row(String logicalKey) async =>
          (await database.downloadTasks.getAll()).firstWhere(
            (task) =>
                _repo.readPayload(task)?.chapterRef.logicalKey == logicalKey,
          );

      // 与单行重试同一套语义：脱离失败态、已完成图片清零，从头重跑。
      final retried = _repo.readPayload(await row('failed'))!;
      expect(retried.stateCode, isNot('failed'));
      expect(retried.completedImages, 0);
      // 暂停的断点不该被批量重试顺手扔掉。
      final untouched = _repo.readPayload(await row('paused'))!;
      expect(untouched.stateCode, 'paused');
      expect(untouched.completedImages, 5);
    });
  });
}
