import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/download_task_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 下载任务仓库。
abstract interface class DownloadTaskRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'DownloadTask';

  Future<DownloadTask?> getById(int id);

  Future<List<DownloadTask>> getAll();

  Future<List<DownloadTask>> listIncomplete();

  Future<List<DownloadTask>> listCompleted();

  Future<List<DownloadTask>> listByComicId(String comicId);

  Future<int> count();

  Future<int> countIncomplete();

  Future<int> put(DownloadTask value);

  Future<List<int>> putMany(List<DownloadTask> values);

  Future<int> removeById(int id);

  Future<int> removeByIds(List<int> ids);

  Future<int> removeAll();

  /// 单事务：写下载记录 + 下载书架根链接。
  Future<int> saveDownloadRecordWithRootLink({
    required UnifiedComicDownload record,
    required String linkUniqueKey,
    required String linkComicKey,
    required String deviceId,
  });

  /// 单事务：写下载记录 + 用户选择的目标文件夹链接。
  ///
  /// [targetFolderSyncIds] 为文件夹 syncId（`null` 表示下载书架根目录）：
  /// - 空列表：用户没指定目标文件夹。已有 active 链接时保持不动，
  ///   否则补一个根目录链接（与 [saveDownloadRecordWithRootLink] 行为一致）；
  /// - 非空：只保证这些位置存在链接（缺失则创建、墓碑则复活），
  ///   并且**不会**额外补根目录链接，避免用户选了子文件夹却同时挂在根目录。
  Future<int> saveDownloadRecordWithLinks({
    required UnifiedComicDownload record,
    required String linkComicKey,
    required List<String?> targetFolderSyncIds,
    required String deviceId,
  });

  Stream<List<DownloadTask>> watchIncomplete();

  /// 只订阅指定漫画的未完成任务，避免详情页因其他漫画进度拉取全表。
  Stream<List<DownloadTask>> watchIncompleteByComicId(String comicId);

  Stream<List<DownloadTask>> watchCompleted();
}
