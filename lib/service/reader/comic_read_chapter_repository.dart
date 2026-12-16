import 'dart:async';

import 'package:zephyr/database/repositories/reader_repository.dart'
    as db_reader;
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';

/// 已读章节仓库。
///
/// 详情页按 `source + comicId` 批量查询已读章节 id；阅读器打开章节时写入。
/// 写入后通过 [changes] 通知详情页重查置灰状态。
class ComicReadChapterRepository {
  ComicReadChapterRepository._();

  static final ComicReadChapterRepository instance =
      ComicReadChapterRepository._();

  /// 已读表（`ComicReadChapter`）变更流：提交/删除后触发，不携带漫画键。
  ///
  /// 直接订阅 SQLite 表级通知，因此阅读器、同步、备份恢复等任何写入都会
  /// 触发；订阅方收到后按当前漫画重查 id 集合。
  Stream<void> get changes => database.changes
      .where(
        (tables) => tables.contains(db_reader.ComicReadChapterRepository.table),
      )
      .map<void>((_) {});

  /// 查询某本漫画已读章节 id 集合。
  Future<Set<String>> readChapterIds({
    required String source,
    required String comicId,
  }) async {
    final resolvedSource = source.trim();
    final resolvedComicId = comicId.trim();
    if (resolvedSource.isEmpty || resolvedComicId.isEmpty) {
      return const <String>{};
    }

    final rows = await database.readChapters.listByComic(
      source: resolvedSource,
      comicId: resolvedComicId,
    );
    return rows
        .map((item) => item.chapterId)
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  /// 标记章节已读；同一章重复调用只刷新阅读时间。
  Future<void> markRead({
    required String source,
    required String comicId,
    required String chapterId,
    required String chapterTitle,
    required int chapterOrder,
  }) async {
    final resolvedSource = source.trim();
    final resolvedComicId = comicId.trim();
    final resolvedChapterId = chapterId.trim();
    if (resolvedSource.isEmpty ||
        resolvedComicId.isEmpty ||
        resolvedChapterId.isEmpty) {
      return;
    }

    final key = comicReadChapterUniqueKey(
      resolvedSource,
      resolvedComicId,
      resolvedChapterId,
    );
    final now = DateTime.now().toUtc();
    final existing = await database.readChapters.getByKey(key);
    final entity =
        existing ??
        ComicReadChapter(
          uniqueKey: key,
          source: resolvedSource,
          comicId: resolvedComicId,
          chapterId: resolvedChapterId,
          chapterTitle: chapterTitle.trim(),
          chapterOrder: chapterOrder,
          readAt: now,
          updatedAt: now,
        );
    entity
      ..chapterTitle = chapterTitle.trim()
      ..chapterOrder = chapterOrder
      ..readAt = now
      ..updatedAt = now;
    await database.readChapters.put(entity);
  }
}
