import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/reader_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 漫画阅读偏好仓库（阅读模式与逐漫画覆盖项）。
abstract interface class ComicReadPreferenceRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicReadPreference';

  Future<ComicReadPreference?> getByKey(String uniqueKey);

  Future<List<ComicReadPreference>> getAll();

  Future<List<ComicReadPreference>> listActive();

  Future<int> count();

  Future<int> put(ComicReadPreference value);

  Future<List<int>> putMany(List<ComicReadPreference> values);

  Future<int> removeAll();
}

/// 已读章节仓库。
abstract interface class ComicReadChapterRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicReadChapter';

  Future<ComicReadChapter?> getByKey(String uniqueKey);

  Future<List<ComicReadChapter>> listByComic({
    required String source,
    required String comicId,
  });

  Future<List<ComicReadChapter>> getAll();

  Future<int> count();

  Future<int> put(ComicReadChapter value);

  Future<List<int>> putMany(List<ComicReadChapter> values);

  Future<int> removeAll();
}
