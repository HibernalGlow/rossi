import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/models/download_task_group.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

DownloadTask _task({
  required int id,
  required String from,
  required String comicId,
  required String comicName,
  required String chapterKey,
  required String chapterTitle,
  bool downloading = false,
  int completed = 0,
  int total = 0,
  String stateCode = 'running',
  String coverUrl = '',
  String coverPath = '',
}) {
  final payload = DownloadTaskJson(
    from: from,
    comicId: comicId,
    comicName: comicName,
    chapterRef: DownloadChapterTaskRef(
      chapterId: chapterKey,
      logicalKey: chapterKey,
      title: chapterTitle,
      order: id,
    ),
    stateCode: stateCode,
    completedImages: completed,
    totalImages: total,
    coverUrl: coverUrl,
    coverPath: coverPath,
  );
  return DownloadTask()
    ..id = id
    ..comicId = comicId
    ..comicName = comicName
    ..isCompleted = false
    ..isDownloading = downloading
    ..status = 'running'
    ..taskInfo = payload;
}

void main() {
  test('同一本漫画的下载中 + 等待 + 失败章节合并成一个分组', () {
    final groups = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        downloading: true,
        completed: 5,
        total: 10,
      ),
      _task(
        id: 2,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterKey: 'ch-2',
        chapterTitle: '第 2 话',
      ),
      _task(
        id: 3,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '测试漫画',
        chapterKey: 'ch-3',
        chapterTitle: '第 3 话',
        stateCode: 'failed',
        completed: 2,
        total: 10,
      ),
    ]);

    // 关键：只出现一次，且只在「正在下载」分区。
    expect(groups.downloadingGroups.length, 1);
    expect(groups.pendingGroups, isEmpty);
    final group = groups.downloadingGroups.single;
    expect(group.groupKey, buildDownloadTaskKey('plugin-a', 'comic-1'));
    expect(group.chapterCount, 3);
    expect(group.downloadingCount, 1);
    expect(group.waitingCount, 1);
    expect(group.failedCount, 1);
    expect(group.hasDownloading, isTrue);
    expect(group.allFailed, isFalse);
    // 整体进度 = 组内进度之和 / 组内总章节数：(0.5 + 0.0 + 0.2) / 3 ≈ 0.2333。
    // 尚未开始的等待章节按 0 计入分母，避免 10 章里仅第 1 章下到 80% 就显示整本 80%。
    expect(group.overallProgress, closeTo(0.7 / 3, 1e-9));
    expect(group.activeTask?.id, 1);
  });

  test('不同漫画各自成组，全部等待的漫画落入等待中分区', () {
    final groups = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        downloading: true,
        completed: 1,
        total: 4,
      ),
      _task(
        id: 2,
        from: 'plugin-a',
        comicId: 'comic-2',
        comicName: '漫画二',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
      ),
    ]);

    expect(groups.downloadingGroups.length, 1);
    expect(groups.pendingGroups.length, 1);
    expect(groups.downloadingGroups.single.comicId, 'comic-1');
    expect(groups.pendingGroups.single.comicId, 'comic-2');
    expect(groups.all.length, 2);
  });

  test('组内整体进度：全部未知返回 null，部分已知按总章节数均摊', () {
    final indeterminate = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        downloading: true,
      ),
    ]);
    expect(indeterminate.downloadingGroups.single.overallProgress, isNull);

    final partiallyKnown = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        downloading: true,
      ),
      _task(
        id: 2,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-2',
        chapterTitle: '第 2 话',
        completed: 3,
        total: 4,
      ),
    ]);
    expect(
      partiallyKnown.downloadingGroups.single.overallProgress,
      closeTo(0.375, 1e-9),
    );
  });

  test('全部失败的漫画标记 allFailed 并落在等待中分区', () {
    final groups = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        stateCode: 'failed',
      ),
      _task(
        id: 2,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-2',
        chapterTitle: '第 2 话',
        stateCode: 'failed',
      ),
    ]);
    expect(groups.downloadingGroups, isEmpty);
    final group = groups.pendingGroups.single;
    expect(group.failedCount, 2);
    expect(group.waitingCount, 0);
    expect(group.allFailed, isTrue);
  });

  test('组封面取组内首个非空 payload 封面', () {
    final groups = groupDownloadTasks([
      _task(
        id: 1,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-1',
        chapterTitle: '第 1 话',
        downloading: true,
      ),
      _task(
        id: 2,
        from: 'plugin-a',
        comicId: 'comic-1',
        comicName: '漫画一',
        chapterKey: 'ch-2',
        chapterTitle: '第 2 话',
        coverUrl: 'https://example.com/c.jpg',
        coverPath: 'cover/c.jpg',
      ),
    ]);
    final group = groups.downloadingGroups.single;
    expect(group.coverUrl, 'https://example.com/c.jpg');
    expect(group.coverPath, 'cover/c.jpg');
  });
}
