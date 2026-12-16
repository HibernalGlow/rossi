import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_state.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_sync.dart';
import 'package:zephyr/page/comic_info/models/chapter_read_state.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/service/comic_follow/comic_follow_service.dart';
import 'package:zephyr/service/reader/chapter_read_mark_service.dart';

export 'package:zephyr/page/comic_follow/cubit/comic_follow_state.dart';

part 'comic_follow_provider.g.dart';

typedef ComicFollowDetectionCallback = Future<ComicFollowDetection?> Function(
  ComicFollow follow,
);

typedef ComicFollowUpdateCallback = Future<void> Function(
  int updateCount, {
  required bool userInitiated,
});

/// 追更 Riverpod 单测可以关闭构造时自动加载，避免并行 load 竞争。
final comicFollowLoadOnCreateProvider = Provider<bool>((ref) => true);

final comicFollowDetectionCallbackProvider =
    Provider<ComicFollowDetectionCallback>(
      (ref) => ComicFollowService.instance.detectChapter,
    );

final comicFollowUpdateCallbackProvider = Provider<ComicFollowUpdateCallback>(
  (ref) => ComicFollowService.instance.notifyUpdate,
);

/// 全局追更状态：追更列表 + 阅读历史 + 筛选/排序。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicFollowProvider`。
@Riverpod(keepAlive: true, name: 'comicFollowNotifierProvider')
class ComicFollowNotifier extends _$ComicFollowNotifier {
  @override
  ComicFollowState build() {
    // 构造期不直接改 state：先返回初始状态，加载放到微任务里触发。
    if (ref.watch(comicFollowLoadOnCreateProvider)) {
      unawaited(Future.microtask(loadFromDatabase));
    }
    return const ComicFollowState();
  }

  /// 从数据库加载到全局内存状态
  Future<void> loadFromDatabase() async {
    if (!ref.mounted) return;
    state = state.copyWith(status: ComicFollowStatus.loading);
    try {
      final data = await ComicFollowService.instance.loadActiveInWorker();
      final chapterMarks = await ChapterReadMarkService.instance
          .allMarksByComic();
      if (!ref.mounted) return;
      state = state.copyWith(
        status: ComicFollowStatus.success,
        items: data.follows,
        histories: data.histories,
        chapterMarks: chapterMarks,
        revision: state.revision + 1,
      );
    } catch (e, s) {
      logger.e('加载追更列表失败', error: e, stackTrace: s);
      if (!ref.mounted) return;
      state = state.copyWith(
        status: ComicFollowStatus.failure,
        result: e.toString(),
      );
    }
  }

  String _uniqueKey(String source, String comicId) =>
      '${source.trim()}:${comicId.trim()}';

  bool isFollowing(String source, String comicId) {
    final key = _uniqueKey(source, comicId);
    return state.items.any((item) => item.uniqueKey == key && !item.deleted);
  }

  ComicFollow? getFollow(String source, String comicId) {
    final key = _uniqueKey(source, comicId);
    try {
      return state.items.firstWhere(
        (item) => item.uniqueKey == key && !item.deleted,
      );
    } on StateError {
      return null;
    }
  }

  void setFilter(ComicFollowFilter filter) {
    if (!ref.mounted) return;
    state = state.copyWith(filter: filter);
  }

  void setSort(ComicFollowSort sort) {
    if (!ref.mounted) return;
    state = state.copyWith(sort: sort);
  }

  Future<void> refreshHistories() async {
    final histories = await ComicFollowService.instance.listActiveHistories();
    final chapterMarks = await ChapterReadMarkService.instance
        .allMarksByComic();
    if (!ref.mounted) return;
    state = state.copyWith(histories: histories, chapterMarks: chapterMarks);
  }

  Future<void> addOrUpdateFollow({
    required String source,
    required String comicId,
    required normal.NormalComicAllInfo info,
    int? lastChapterCount,
  }) async {
    final now = DateTime.now().toUtc();
    final key = _uniqueKey(source, comicId);
    final comicInfo = info.comicInfo;
    final detected = lastChapterCount ?? info.eps.length;
    final latest = info.eps.isEmpty
        ? null
        : info.eps.reduce(
            (left, right) => left.order >= right.order ? left : right,
          );
    final latestChapterTitle = latest == null ? '' : latest.name;

    // 直接从数据库查询，避免仅依赖内存状态导致重复插入违反唯一约束
    final existing = await ComicFollowService.instance.getFollowByUniqueKey(
      key,
    );
    ComicFollow follow;
    if (existing != null) {
      follow = existing.copyWith(
        source: source.trim(),
        comicId: comicId.trim(),
        title: comicInfo.title,
        description: comicInfo.description,
        cover: comicInfo.cover,
        creator: comicInfo.creator,
        titleMeta: comicInfo.titleMeta,
        metadata: comicInfo.metadata,
        lastChapterCount: detected,
        detectedChapterCount: detected,
        detectedChapterTitle: latestChapterTitle,
        hasUpdate: false,
        lastCheckFailed: false,
        updateTime: now,
        deleted: false,
        updatedAt: now,
      );
    } else {
      follow = ComicFollow(
        uniqueKey: key,
        source: source.trim(),
        comicId: comicId.trim(),
        title: comicInfo.title,
        description: comicInfo.description,
        cover: comicInfo.cover,
        creator: comicInfo.creator,
        titleMeta: comicInfo.titleMeta,
        metadata: comicInfo.metadata,
        lastChapterCount: detected,
        detectedChapterCount: detected,
        detectedChapterTitle: latestChapterTitle,
        hasUpdate: false,
        lastCheckFailed: false,
        updateTime: now,
        deleted: false,
        createdAt: now,
        updatedAt: now,
        schemaVersion: 1,
      );
    }

    await ComicFollowService.instance.putFollow(follow);
    if (!ref.mounted) return;

    final newItems = List<ComicFollow>.from(state.items);
    final index = newItems.indexWhere(
      (item) => item.uniqueKey == follow.uniqueKey,
    );
    if (index >= 0) {
      newItems[index] = follow;
    } else {
      newItems.add(follow);
    }
    state = state.copyWith(
      status: ComicFollowStatus.success,
      items: newItems,
      revision: state.revision + 1,
    );
  }

  /// 进在线详情即确认：把当前线上总数记为已确认基线并清掉红点。
  ///
  /// [onlineChapterCount]/[onlineLatestTitle] 必须来自**在线详情**
  /// （`PluginComicDetailSource.eps`），下载快照/本地记录不要传——
  /// 那是已下载数，语义不对，只增不减的守卫也救不了。
  /// 无需同步（未追更/已删除/数没变大）时返回 null。
  Future<ComicFollow?> syncFollowFromDetailAndPersist({
    required String source,
    required String comicId,
    required int onlineChapterCount,
    required String onlineLatestTitle,
  }) async {
    final updated = resolveFollowSyncFromDetail(
      follow: getFollow(source, comicId),
      onlineChapterCount: onlineChapterCount,
      onlineLatestTitle: onlineLatestTitle,
      now: DateTime.now().toUtc(),
    );
    if (updated == null) return null;
    await ComicFollowService.instance.putFollow(updated);
    if (!ref.mounted) return updated;
    final newItems = List<ComicFollow>.from(state.items);
    final index = newItems.indexWhere(
      (item) => item.uniqueKey == updated.uniqueKey,
    );
    if (index >= 0) {
      newItems[index] = updated;
    } else {
      newItems.add(updated);
    }
    state = state.copyWith(items: newItems, revision: state.revision + 1);
    return updated;
  }

  Future<void> removeFollow(String source, String comicId) async {
    final existing = getFollow(source, comicId);
    if (existing == null) {
      return;
    }
    final now = DateTime.now().toUtc();
    final removed = existing.copyWith(deleted: true, updatedAt: now);
    await ComicFollowService.instance.putFollow(removed);
    if (!ref.mounted) return;

    final newItems = state.items
        .where((item) => item.uniqueKey != removed.uniqueKey || item.deleted)
        .toList();
    state = state.copyWith(items: newItems, revision: state.revision + 1);
  }

  /// 全部标为已读：把每条的 lastChapterCount 对齐到 detectedChapterCount，
  /// 清掉未读徽标。不碰 detected 数据，只是确认“我看到了当前最新”。
  Future<void> markAllAsRead() async {
    final now = DateTime.now().toUtc();
    final marksAfter = <String, Map<String, ChapterMark>>{};
    final newItems = <ComicFollow>[];
    for (final item in state.items) {
      if (item.deleted || !state.hasUnreadUpdate(item)) {
        newItems.add(item);
        continue;
      }
      final marks = state.marksFor(item);
      if (marks.isNotEmpty) {
        final unreadChapterIds = [
          for (final entry in marks.entries)
            if (!entry.value.markedRead) entry.key,
        ];
        if (unreadChapterIds.isNotEmpty) {
          await ChapterReadMarkService.instance.removeMarksOf(
            item.source,
            item.comicId,
            unreadChapterIds,
          );
          marksAfter[item.uniqueKey] = {
            for (final entry in marks.entries)
              if (entry.value.markedRead) entry.key: entry.value,
          };
        }
      }
      final marked = item.copyWith(
        lastChapterCount: item.detectedChapterCount,
        hasUpdate: false,
        updatedAt: now,
      );
      await ComicFollowService.instance.putFollow(marked);
      newItems.add(marked);
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      items: newItems,
      chapterMarks: marksAfter.isEmpty
          ? state.chapterMarks
          : {...state.chapterMarks, ...marksAfter},
      revision: state.revision + 1,
    );
  }

  Future<int> checkUpdates({bool userInitiated = false}) async {
    if (state.isCheckingUpdates) {
      return 0;
    }
    state = state.copyWith(isCheckingUpdates: true);

    int updateCount = 0;
    final follows = state.items.where((e) => !e.deleted).toList();

    for (final follow in follows) {
      final hasUpdate = await _checkSingleUpdate(follow);
      if (hasUpdate) {
        updateCount++;
      }
    }

    if (!ref.mounted) return updateCount;
    state = state.copyWith(isCheckingUpdates: false);

    if (updateCount > 0) {
      await ref.read(comicFollowUpdateCallbackProvider)(
        updateCount,
        userInitiated: userInitiated,
      );
    }

    return updateCount;
  }

  /// 检测单部追更漫画，返回是否真的有更新
  Future<bool> checkUpdateForItem(ComicFollow follow) async {
    final hasUpdate = await _checkSingleUpdate(follow);
    if (hasUpdate) {
      await ref.read(comicFollowUpdateCallbackProvider)(1, userInitiated: true);
    }
    return hasUpdate;
  }

  Future<bool> _checkSingleUpdate(ComicFollow follow) async {
    final wasUnread = state.hasUnreadUpdate(follow);
    final detection = await ref.read(comicFollowDetectionCallbackProvider)(
      follow,
    );
    final detected = detection?.chapterCount;
    final now = DateTime.now().toUtc();

    ComicFollow updated;
    if (detected == null) {
      updated = follow.copyWith(
        lastCheckFailed: true,
        updateTime: now,
        updatedAt: now,
      );
    } else if (detected > follow.lastChapterCount) {
      final history = state.historyFor(follow);
      final readThroughLatest =
          history != null &&
          history.chapterOrder > 0 &&
          history.chapterOrder >= detected;
      updated = follow.copyWith(
        detectedChapterCount: detected,
        detectedChapterTitle: detection!.latestChapterTitle,
        hasUpdate: !readThroughLatest,
        lastCheckFailed: false,
        updateTime: now,
        updatedAt: now,
      );
    } else {
      updated = follow.copyWith(
        detectedChapterCount: detected,
        detectedChapterTitle: detection!.latestChapterTitle,
        hasUpdate: false,
        lastCheckFailed: false,
        updateTime: now,
        updatedAt: now,
      );
    }

    await ComicFollowService.instance.putFollow(updated);
    if (!ref.mounted) return false;

    final newItems = List<ComicFollow>.from(state.items);
    final index = newItems.indexWhere(
      (item) => item.uniqueKey == updated.uniqueKey,
    );
    if (index >= 0) {
      newItems[index] = updated;
    } else {
      newItems.add(updated);
    }
    state = state.copyWith(items: newItems, revision: state.revision + 1);

    return state.hasUnreadUpdate(updated) && !wasUnread;
  }
}
