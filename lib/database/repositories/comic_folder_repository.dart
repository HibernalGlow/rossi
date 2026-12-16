import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/comic_folder_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 漫画文件夹仓库（收藏/历史/下载三套目录树共用一张表）。
abstract interface class ComicFolderRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicFolder';

  Future<ComicFolder?> getById(int id);

  Future<ComicFolder?> getByUniqueKey(String uniqueKey);

  Future<ComicFolder?> getBySyncId(String syncId);

  Future<List<ComicFolder>> getAll();

  Future<List<ComicFolder>> listByType(
    String typeData, {
    bool ascending = true,
  });

  Future<List<ComicFolder>> listChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = true,
  });

  /// 某类型下所有未软删除的文件夹，按 createdAt 排序。
  Future<List<ComicFolder>> listActiveByType(
    String typeData, {
    bool ascending = false,
  });

  /// 某路径下未软删除的直接子文件夹，按 createdAt 排序。
  Future<List<ComicFolder>> listActiveChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = false,
  });

  Future<List<ComicFolder>> listBySyncIds(List<String> syncIds);

  Future<int> count();

  Future<int> put(ComicFolder value);

  Future<List<int>> putMany(List<ComicFolder> values);

  Future<int> removeById(int id);

  Future<int> removeByType(String typeData);

  Future<int> removeAll();
}

/// 漫画链接仓库：把漫画挂进收藏/历史/下载文件夹。
abstract interface class ComicLinkRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicLink';

  Future<ComicLink?> getById(int id);

  Future<ComicLink?> getByUniqueKey(String uniqueKey);

  Future<List<ComicLink>> getAll();

  Future<List<ComicLink>> listByType(String typeData, {bool ascending = true});

  Future<List<ComicLink>> listByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = true,
  });

  /// 某类型下全部未软删除的链接，按 createdAt 排序。
  Future<List<ComicLink>> listActiveByType(
    String typeData, {
    bool ascending = false,
  });

  /// 某路径下未软删除的链接，按 createdAt 排序。
  Future<List<ComicLink>> listActiveByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = false,
  });

  /// 书架分页查询：按目录与排序取一页未软删除的链接。
  Future<List<ComicLink>> listShelfLinks({
    required String typeData,
    String? folderSyncId,
    bool allFolders = false,
    String sort = 'dd',
    int offset = 0,
    int limit = 200,
  });

  /// 各文件夹下未软删除链接数，键为文件夹 syncId（空串表示根目录）。
  Future<Map<String, int>> countActiveByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  });

  /// 每个文件夹下最新加入的未删除漫画链接，用于文件夹自动封面。
  Future<Map<String, String>> latestComicKeyByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  });

  /// 漫画在某类型下未软删除的全部链接（含根目录）。
  Future<List<ComicLink>> listActiveByComic(
    String comicUniqueKey,
    String typeData,
  );

  Future<List<ComicLink>> listByComic(
    String comicUniqueKey, {
    String? typeData,
  });

  Future<List<ComicLink>> listByFolderSyncIds(
    List<String> syncIds, {
    String? typeData,
  });

  Future<int> count();

  Future<int> put(ComicLink value);

  Future<List<int>> putMany(List<ComicLink> values);

  Future<int> removeById(int id);

  Future<int> removeByType(String typeData);

  Future<int> removeAll();
}
