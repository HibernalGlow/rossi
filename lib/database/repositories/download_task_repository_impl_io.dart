/// `download_task_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `download_task_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_rust_bridge/flutter_rust_bridge.dart';
import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/download_task_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;
import 'package:zephyr/util/async/worker_pool.dart';

/// 超过该长度的 DownloadTask JSON 数组交给常驻 worker 池解码，
/// 避免大量章节排队时在 UI 主线程同步双重 jsonDecode 引发滑动掉帧。
const int _kWorkerDecodeThresholdChars = 32 * 1024;

List<DownloadTask> _decodeDownloadTasksJson(String json) =>
    decodeRecordsJson(json, DownloadTask.fromJson);

Future<List<DownloadTask>> _decodeDownloadTasks(String json) {
  if (json.length < _kWorkerDecodeThresholdChars) {
    return Future<List<DownloadTask>>.value(_decodeDownloadTasksJson(json));
  }
  return runInWorker(() => _decodeDownloadTasksJson(json));
}

class SqliteDownloadTaskRepository implements DownloadTaskRepository {
  final BreezeDatabase db;

  const SqliteDownloadTaskRepository(this.db);

  static const String table = DownloadTaskRepository.table;

  @override
  Future<DownloadTask?> getById(int id) async => decodeRecordJson(
    await rust.dbDownloadTasksGetById(handle: db.activeHandle, id: id),
    DownloadTask.fromJson,
  );

  @override
  Future<List<DownloadTask>> getAll() async => _decodeDownloadTasks(
    await rust.dbDownloadTasksGetAll(handle: db.activeHandle),
  );

  @override
  Future<List<DownloadTask>> listIncomplete() async => _decodeDownloadTasks(
    await rust.dbDownloadTasksListIncomplete(handle: db.activeHandle),
  );

  @override
  Future<List<DownloadTask>> listCompleted() async => _decodeDownloadTasks(
    await rust.dbDownloadTasksListCompleted(handle: db.activeHandle),
  );

  @override
  Future<List<DownloadTask>> listByComicId(String comicId) async =>
      _decodeDownloadTasks(
        await rust.dbDownloadTasksListByComicId(
          handle: db.activeHandle,
          comicId: comicId,
        ),
      );

  @override
  Future<int> count() => rust.dbDownloadTasksCount(handle: db.activeHandle);

  /// 未完成任务数（`isCompleted = 0`），下载队列长度用。
  @override
  Future<int> countIncomplete() =>
      rust.dbDownloadTasksCountIncomplete(handle: db.activeHandle);

  @override
  Future<int> put(DownloadTask value) async {
    final id = await rust.dbDownloadTasksPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<DownloadTask> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbDownloadTasksPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeById(int id) =>
      rust.dbDownloadTasksRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeByIds(List<int> ids) async {
    if (ids.isEmpty) return 0;
    return rust.dbDownloadTasksRemoveByIds(
      handle: db.activeHandle,
      ids: Int64List.fromList(ids),
    );
  }

  @override
  Future<int> removeAll() =>
      rust.dbDownloadTasksRemoveAll(handle: db.activeHandle);

  /// 下载记录 + 根目录下载链接同事务提交。
  ///
  /// 下载完成时两者必须原子落库：记录写成功但链接缺失会让书架看不到这本
  /// 下载，链接写成功但记录缺失则是悬空链接（事务在 Rust 侧）。
  /// 链接已存在且未软删除时不动它（与 `ComicLinkService.addComic` 一致）。
  @override
  Future<int> saveDownloadRecordWithRootLink({
    required UnifiedComicDownload record,
    required String linkUniqueKey,
    required String linkComicKey,
    required String deviceId,
  }) async {
    final id = await rust.dbDownloadTasksSaveDownloadRecordWithRootLink(
      handle: db.activeHandle,
      recordJson: jsonEncode(record.toJson()),
      linkUniqueKey: linkUniqueKey,
      linkComicKey: linkComicKey,
      deviceId: deviceId,
    );
    record.id = id;
    return id;
  }

  /// 下载记录 + 用户选择的目标文件夹链接同事务提交。
  ///
  /// 与 [saveDownloadRecordWithRootLink] 的区别：这里尊重用户选择的下载
  /// 文件夹，`targetFolderSyncIds` 非空时只保证这些位置存在链接，不再额外
  /// 补根目录链接（否则用户在子文件夹里下载的漫画会同时挂在根目录）。
  /// 空列表则保持旧语义：已有 active 链接不动，没有才补根目录。
  @override
  Future<int> saveDownloadRecordWithLinks({
    required UnifiedComicDownload record,
    required String linkComicKey,
    required List<String?> targetFolderSyncIds,
    required String deviceId,
  }) async {
    var recordId = 0;
    await db.transaction((_) async {
      // 事务内必须用 `activeHandle` 取事务连接，事务外的句柄会绕过事务。
      recordId = await rust.dbDownloadsPut(
        handle: db.activeHandle,
        recordJson: jsonEncode(record.toJson()),
      );
      final activeLinks = decodeRecordsJson(
        await rust.dbLinksListActiveByComic(
          handle: db.activeHandle,
          comicUniqueKey: linkComicKey,
          typeData: 'download',
        ),
        ComicLink.fromJson,
      );

      // 去重：同一 syncId 只处理一次，null 表示根目录。
      final wanted = <String?>{...targetFolderSyncIds};
      if (wanted.isEmpty) {
        if (activeLinks.isNotEmpty) return;
        wanted.add(null);
      }
      for (final syncId in wanted) {
        await _ensureDownloadLink(
          comicKey: linkComicKey,
          folderSyncId: syncId,
          deviceId: deviceId,
        );
      }
    });
    record.id = recordId;
    return recordId;
  }

  /// 创建 / 复活某漫画在指定下载文件夹下的链接。
  Future<void> _ensureDownloadLink({
    required String comicKey,
    required String? folderSyncId,
    required String deviceId,
  }) async {
    final uniqueKey = '$comicKey|${folderSyncId ?? ''}|download';
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final raw = await rust.dbLinksGetByUniqueKey(
      handle: db.activeHandle,
      uniqueKey: uniqueKey,
    );
    final existing = decodeRecordJson(raw, ComicLink.fromJson);
    if (existing == null) {
      await rust.dbLinksPut(
        handle: db.activeHandle,
        recordJson: jsonEncode(
          ComicLink(
            uniqueKey: uniqueKey,
            comicUniqueKey: comicKey,
            folderSyncId: folderSyncId,
            typeData: 'download',
            versionVector: {deviceId: 1},
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ),
      );
      return;
    }
    if (existing.deletedAt == null) return;
    // Tombstone 复活：重置删除标记与创建时间，并 bump 版本向量避免同步冲突。
    existing
      ..deletedAt = null
      ..createdAt = now
      ..updatedAt = now
      ..versionVector = bumpVersionVector(existing.versionVector, deviceId);
    await rust.dbLinksPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(existing.toJson()),
    );
  }

  @override
  Stream<List<DownloadTask>> watchIncomplete() =>
      _watchCoalesced(listIncomplete);

  @override
  Stream<List<DownloadTask>> watchIncompleteByComicId(String comicId) {
    final trimmed = comicId.trim();
    return _watchCoalesced(() async {
      final tasks = await listByComicId(trimmed);
      return <DownloadTask>[
        for (final task in tasks)
          if (!task.isCompleted) task,
      ];
    });
  }

  @override
  Stream<List<DownloadTask>> watchCompleted() => _watchCoalesced(listCompleted);

  /// 合并短时间内连续触发的 `DownloadTask` 表变更：
  /// 首次订阅立即查一次；后续表变更若正在查询或未满最小间隔，
  /// 仅标记 dirty 并在窗口结束时拉取最新快照，防止积压全表查询拖垮 UI。
  Stream<List<DownloadTask>> _watchCoalesced(
    Future<List<DownloadTask>> Function() loader, {
    Duration minInterval = const Duration(milliseconds: 50),
  }) {
    late final StreamController<List<DownloadTask>> controller;
    StreamSubscription<Set<String>>? sub;
    Timer? trailingTimer;
    var inFlight = false;
    var dirty = false;
    var closed = false;
    DateTime? lastEmitAt;

    Future<void> runLoad() async {
      if (closed || inFlight) {
        dirty = true;
        return;
      }
      inFlight = true;
      dirty = false;
      try {
        final data = await loader();
        if (!closed) {
          lastEmitAt = DateTime.now();
          controller.add(data);
        }
      } catch (e, s) {
        if (!closed) controller.addError(e, s);
      } finally {
        inFlight = false;
      }
      if (!closed && dirty) {
        dirty = false;
        trailingTimer?.cancel();
        trailingTimer = Timer(minInterval, () {
          if (!closed) unawaited(runLoad());
        });
      }
    }

    void scheduleLoad() {
      if (closed) return;
      if (inFlight) {
        dirty = true;
        return;
      }
      final last = lastEmitAt;
      if (last != null) {
        final elapsed = DateTime.now().difference(last);
        if (elapsed < minInterval) {
          dirty = true;
          trailingTimer ??= Timer(minInterval - elapsed, () {
            trailingTimer = null;
            if (!closed && dirty) {
              unawaited(runLoad());
            }
          });
          return;
        }
      }
      unawaited(runLoad());
    }

    controller = StreamController<List<DownloadTask>>(
      onListen: () {
        unawaited(runLoad());
        sub = db.changes
            .where((tables) => tables.contains(table))
            .listen((_) => scheduleLoad());
      },
      onCancel: () async {
        closed = true;
        trailingTimer?.cancel();
        trailingTimer = null;
        await sub?.cancel();
        sub = null;
      },
    );
    return controller.stream;
  }
}
