import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/comic_chapter_read_mark_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 章节人为已读标记仓库（Rossi 扩展）。
abstract interface class ComicChapterReadMarkRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicChapterReadMark';

  Future<ComicChapterReadMark?> getByKey(String uniqueKey);

  Future<List<ComicChapterReadMark>> listByComic({
    required String source,
    required String comicId,
  });

  Future<List<ComicChapterReadMark>> getAll();

  Future<int> count();

  Future<int> put(ComicChapterReadMark value);

  Future<List<int>> putMany(List<ComicChapterReadMark> values);

  Future<int> removeAll();
}
