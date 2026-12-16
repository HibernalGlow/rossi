import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/unified_comic_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 统一收藏仓库（软删除即同步墓碑）。
abstract interface class UnifiedComicFavoriteRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'UnifiedComicFavorite';

  Future<UnifiedComicFavorite?> getById(int id);

  Future<UnifiedComicFavorite?> getByKey(String uniqueKey);

  /// 批量按 uniqueKey 取行（`IN` 分块，避免 SQLite 变量上限）。
  Future<List<UnifiedComicFavorite>> getByKeys(List<String> uniqueKeys);

  Future<List<UnifiedComicFavorite>> getAll();

  /// 按来源取 uniqueKey（删除插件清理用，只读键不解码整行）。
  Future<List<String>> listKeysBySource(String source);

  Future<List<UnifiedComicFavorite>> listActive();

  Future<List<String>> listActiveKeys();

  Future<int> count();

  Future<int> put(UnifiedComicFavorite value);

  Future<List<int>> putMany(List<UnifiedComicFavorite> values);

  Future<int> markDeletedByKey(String uniqueKey);

  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys);

  Future<int> removeById(int id);

  Future<int> removeAll();

  Stream<List<UnifiedComicFavorite>> watchActive();

  Stream<Set<String>> watchActiveKeys();
}

/// 统一阅读历史仓库（软删除即同步墓碑）。
abstract interface class UnifiedComicHistoryRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'UnifiedComicHistory';

  Future<UnifiedComicHistory?> getById(int id);

  Future<UnifiedComicHistory?> getByKey(String uniqueKey);

  /// 批量按 uniqueKey 取行（`IN` 分块，避免 SQLite 变量上限）。
  Future<List<UnifiedComicHistory>> getByKeys(List<String> uniqueKeys);

  Future<List<UnifiedComicHistory>> getAll();

  /// 按来源取 uniqueKey（删除插件清理用，只读键不解码整行）。
  Future<List<String>> listKeysBySource(String source);

  Future<List<UnifiedComicHistory>> listActive({
    bool ascending = false,
    int? limit,
    int? offset,
  });

  /// 追更页加载用：整表历史查询与解码不占 UI isolate。
  Future<List<UnifiedComicHistory>> listActiveInWorker();

  Future<int> count();

  Future<int> put(UnifiedComicHistory value);

  /// 阅读器周期保存专用：单条 upsert 走 Rust 侧的阻塞线程池。
  Future<int> putInWorker(UnifiedComicHistory value);

  Future<List<int>> putMany(List<UnifiedComicHistory> values);

  Future<int> markDeletedByKey(String uniqueKey);

  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys);

  Future<int> removeById(int id);

  Future<int> removeAll();

  Stream<List<UnifiedComicHistory>> watchActive({bool ascending = false});
}

/// 统一下载记录仓库（下载入口/阅读器/备份共用）。
abstract interface class UnifiedComicDownloadRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'UnifiedComicDownload';

  Future<UnifiedComicDownload?> getById(int id);

  Future<UnifiedComicDownload?> getByKey(String uniqueKey);

  /// 批量按 uniqueKey 取行（`IN` 分块，避免 SQLite 变量上限）。
  Future<List<UnifiedComicDownload>> getByKeys(List<String> uniqueKeys);

  /// 只取 `chapters`（阅读器 worker 用；大字段分开取可少一半 JSON 往返）。
  Future<String?> getChaptersJson(String uniqueKey);

  /// 只取 `detailJson`（chapters 无图片时兜底，或历史页解析 ComicInfo）。
  Future<String?> getDetailJson(String uniqueKey);

  /// 章节角标用：一次取回 `chapters`/`detailJson` 两个大字段。
  Future<({String chapters, String detailJson})?> getChapterPayload(
    String uniqueKey,
  );

  /// 书架用轻量行：不读 `chapters`/`detailJson`（章节含全部图片信息，量很大）。
  Future<List<UnifiedComicDownload>> getShelfByKeys(List<String> uniqueKeys);

  /// 按 comicId 取第一条下载记录（用于来源不一致时的兜底查找）。
  Future<UnifiedComicDownload?> getFirstByComicId(String comicId);

  Future<List<UnifiedComicDownload>> getAll();

  /// 按来源取 uniqueKey（删除插件清理用，只读键不解码整行）。
  Future<List<String>> listKeysBySource(String source);

  /// 只核对当前下载的路径，不读取整本的元数据。
  Future<String?> getActiveStorageRoot(String uniqueKey);

  /// 列出所有仍有未删除下载记录的来源标识（包含 Ptilo 等外部来源）。
  Future<List<String>> listActiveSources();

  Future<List<UnifiedComicDownload>> listActive();

  Future<int> count();

  Future<int> put(UnifiedComicDownload value);

  Future<List<int>> putMany(List<UnifiedComicDownload> values);

  Future<int> removeById(int id);

  Future<int> removeAll();

  /// 监听某个下载记录是否存在。
  Stream<bool> watchExists(String uniqueKey);
}
