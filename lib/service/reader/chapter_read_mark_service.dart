import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/models/chapter_read_state.dart';

/// 章节人为标记的读写口（基于 SQLite `ComicChapterReadMark` 表）。
class ChapterReadMarkService {
  const ChapterReadMarkService();

  static const instance = ChapterReadMarkService();

  /// 同步与唯一约束用的键拼法，与历史表同源；不要反向切分它。
  String markKey(String source, String comicId, String chapterId) =>
      '${source.trim()}:${comicId.trim()}:${chapterId.trim()}';

  /// 追更页/统计侧按漫画聚合用的键，与 `ComicFollow.uniqueKey` 同形。
  String comicKey(String source, String comicId) =>
      '${source.trim()}:${comicId.trim()}';

  /// 某部漫画的人为标记：`chapterId -> ChapterMark`，已排除墓碑行。
  Future<Map<String, ChapterMark>> marksOf(
    String source,
    String comicId,
  ) async {
    final rows = await database.chapterReadMarks.listByComic(
      source: source.trim(),
      comicId: comicId.trim(),
    );
    return _marksOfRows(rows);
  }

  /// 全库标记，按 `comicKey` 聚合，供追更统计一次性取数（不逐部漫画查库）。
  Future<Map<String, Map<String, ChapterMark>>> allMarksByComic() async {
    final grouped = <String, Map<String, ChapterMark>>{};
    for (final row in await database.chapterReadMarks.getAll()) {
      if (row.deleted) continue;
      grouped.putIfAbsent(
        comicKey(row.source, row.comicId),
        () => <String, ChapterMark>{},
      )[row.chapterId] = ChapterMark(
        markedRead: row.markedRead,
        order: row.chapterOrder,
      );
    }
    return grouped;
  }

  static Map<String, ChapterMark> _marksOfRows(
    List<ComicChapterReadMark> rows,
  ) {
    final marks = <String, ChapterMark>{};
    for (final row in rows) {
      if (row.deleted) continue;
      marks[row.chapterId] = ChapterMark(
        markedRead: row.markedRead,
        order: row.chapterOrder,
      );
    }
    return marks;
  }

  /// 写入或复活一批标记。同一批共用一个时间戳，LWW 才有可比性。
  Future<void> putMarks(
    Iterable<ComicChapterReadMark> marks, {
    DateTime? updatedAt,
  }) async {
    final list = marks.toList();
    if (list.isEmpty) return;
    final now = (updatedAt ?? DateTime.now().toUtc()).toUtc();
    final toPut = <ComicChapterReadMark>[];
    for (final mark in list) {
      final existing = await database.chapterReadMarks.getByKey(mark.uniqueKey);
      if (existing == null) {
        mark
          ..updatedAt = now
          ..deleted = false;
        toPut.add(mark);
        continue;
      }
      existing
        ..chapterOrder = mark.chapterOrder
        ..markedRead = mark.markedRead
        ..deleted = false
        ..updatedAt = now;
      toPut.add(existing);
    }
    await database.chapterReadMarks.putMany(toPut);
    logger.d('[chapterReadMark] 写入 ${toPut.length} 条章节标记');
  }

  /// 墓碑化某部漫画里的一批章节标记（库里没有的键跳过）。
  Future<void> removeMarksOf(
    String source,
    String comicId,
    Iterable<String> chapterIds, {
    DateTime? updatedAt,
  }) async {
    final targets = chapterIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    if (targets.isEmpty) return;
    final now = (updatedAt ?? DateTime.now().toUtc()).toUtc();
    final rows = await database.chapterReadMarks.listByComic(
      source: source.trim(),
      comicId: comicId.trim(),
    );
    final tombstones = <ComicChapterReadMark>[
      for (final mark in rows)
        if (!mark.deleted && targets.contains(mark.chapterId))
          mark
            ..deleted = true
            ..updatedAt = now,
    ];
    if (tombstones.isEmpty) return;
    await database.chapterReadMarks.putMany(tombstones);
    logger.d('[chapterReadMark] 墓碑化 ${tombstones.length} 条章节标记');
  }

  /// 组装一条标记。
  ComicChapterReadMark buildMark({
    required String source,
    required String comicId,
    required String chapterId,
    required int chapterOrder,
    required bool markedRead,
  }) {
    final now = DateTime.now().toUtc();
    return ComicChapterReadMark(
      uniqueKey: markKey(source, comicId, chapterId),
      source: source.trim(),
      comicId: comicId.trim(),
      chapterId: chapterId.trim(),
      chapterOrder: chapterOrder,
      markedRead: markedRead,
      updatedAt: now,
      deleted: false,
    );
  }
}
