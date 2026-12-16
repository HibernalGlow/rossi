import 'dart:async';

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/repositories/comic_folder_repository.dart';
import 'package:zephyr/database/repositories/comic_follow_repository.dart';
import 'package:zephyr/database/repositories/download_task_repository.dart';
import 'package:zephyr/database/repositories/legacy_comic_repository.dart';
import 'package:zephyr/database/repositories/plugin_repository.dart';
import 'package:zephyr/database/repositories/reader_repository.dart';
import 'package:zephyr/database/repositories/comic_chapter_read_mark_repository.dart';
import 'package:zephyr/database/repositories/search_bookmark_repository.dart';
import 'package:zephyr/database/repositories/search_subscription_repository.dart';
import 'package:zephyr/database/repositories/unified_comic_repository.dart';
import 'package:zephyr/database/repositories/user_setting_repository.dart';
import 'package:zephyr/database/database_opener.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/model/comic_info_meta.dart';

/// 应用数据库门面（抽象网关）：各领域仓库 + 粗粒度原子操作。
///
/// 业务侧（UI / BLoC / service）只依赖这层业务语义接口与 `repositories/` 下的
/// 仓库接口，不接触 SQLite 句柄、裸 SQL、显式事务、`BreezeDatabase` 或 worker
/// isolate 的重建细节：这些都留在 `lib/database/` 内部（SQLite 实现见
/// `SqliteDatabase`），Web（WASM）换成连 `breeze-server` 的 `RemoteDatabase`。
/// 具体实现由 `database_opener.dart` 按平台选择。
abstract interface class Database {
  /// 打开（或创建）应用数据库。
  static Future<Database> open({
    required String path,
    required String legacyObjectBoxDir,
    bool archiveLegacyData = false,
    String storageMode = 'private_pending_freya',
    String? freyaRoot,
  }) {
    return openDatabase(
      path: path,
      legacyObjectBoxDir: legacyObjectBoxDir,
      archiveLegacyData: archiveLegacyData,
      storageMode: storageMode,
      freyaRoot: freyaRoot,
    );
  }

  UserSettingRepository get userSettings;
  PluginRepository get plugins;
  UnifiedComicFavoriteRepository get favorites;
  UnifiedComicHistoryRepository get histories;
  UnifiedComicDownloadRepository get downloads;
  ComicFolderRepository get folders;
  ComicLinkRepository get links;
  ComicFollowRepository get follows;
  ComicReadPreferenceRepository get readPreferences;
  ComicReadChapterRepository get readChapters;
  ComicChapterReadMarkRepository get chapterReadMarks;
  SearchBookmarkRepository get bookmarks;
  SearchSubscriptionRepository get searchSubscriptions;
  DownloadTaskRepository get downloadTasks;
  LegacyComicRepository get legacy;

  /// 表变更广播：每次写入后给出受影响的表名集合。
  Stream<Set<String>> get changes;

  /// 核对原下载记录后，一次提交漫画编辑及关联书架记录。
  Future<UnifiedComicDownload> saveEditedDownload({
    required UnifiedComicDownload original,
    required String chapters,
    required String detailJson,
    String? titleOverride,
    ComicImage? coverOverride,
  });

  /// 原子替换云同步覆盖的全部漫画域数据（收藏/历史/追更/搜索订阅/文件夹/链接/
  /// 阅读设置与进度）。
  ///
  /// SQLite 实现内部包在单个写事务内；C/S 模式下可直接对应服务端单个原子接口。
  Future<void> replaceSyncedComicData({
    required List<UnifiedComicFavorite> favorites,
    required List<UnifiedComicHistory> histories,
    required List<ComicFollow> follows,
    required List<SearchSubscription> searchSubscriptions,
    required List<ComicReadPreference> readPreferences,
    required List<ComicReadChapter> readChapters,
    required List<ComicChapterReadMark> chapterReadMarks,
    required List<ComicFolder> folders,
    required List<ComicLink> links,
  });

  /// 数据备份/启动快照使用的全库 JSON（键名与旧 ObjectBox 备份保持兼容）。
  ///
  /// [includeDownloadFolders] 为 false 时不导出下载书架的文件夹和链接，
  /// 用于“不包含已下载漫画”的备份；本机下载目录结构仍由导入方保留。
  Future<String> collectAllDataJson({
    bool removeIds = false,
    bool includeDownloadFolders = true,
  });

  /// 在 worker 池内读取全库 JSON 并落盘（全库序列化/编码不占 UI isolate）。
  Future<void> writeAllDataJsonFileAsync(
    String path, {
    bool removeIds = false,
    bool includeDownloadFolders = true,
  });

  /// 在 worker 池内原子导入备份数据（清库 + 恢复全部表，失败回滚）。
  ///
  /// [dataJsonPath] 为备份内 `objectbox.json` 路径（不存在时传 null，仅清空数据）；
  /// [includeDownloads] 为 false 时保留本机下载记录与下载书架目录；
  /// [deviceId] 用于恢复文件夹/链接时递增版本向量计数。
  Future<GlobalSettingState?> restoreBackupData({
    required String? dataJsonPath,
    required bool includeDownloads,
    required String deviceId,
  });

  /// 在后台 isolate 执行一次数据库任务。
  ///
  /// [task] 收到在目标 isolate 内重建的 [Database]；入参（闭包捕获的纯数据）
  /// 与返回值都必须可跨 isolate 发送，任务内也不能读 `main.dart` 的全局状态。
  /// debug 走常驻 worker 池，release/profile 走 `compute`，与大字段读取一致。
  Future<R> runInIsolateWithDb<R>(FutureOr<R> Function(Database db) task);

  /// 在常驻 worker 池执行一次数据库任务（高频、结果小，避免反复 spawn）。
  Future<R> runInWorkerWithDb<R>(FutureOr<R> Function(Database db) task);

  /// 保存插件配置 JSON 文本（QJS 宿主路由使用同一套 Rust 实现）。
  Future<String> savePluginConfigValueJson(
    String pluginName,
    String key,
    String valueJson,
  );

  /// 读取插件配置，返回 `{"ok":true,"value":...}` JSON 文本。
  Future<String> loadPluginConfigValueJson(
    String pluginName,
    String key,
    String fallbackJson,
  );

  Future<void> close();
}

/// 该漫画还有未完成的下载任务，按当前策略禁止编辑。
class ComicEditLockedException implements Exception {
  const ComicEditLockedException();

  @override
  String toString() => 'comic has incomplete download tasks';
}

extension DownloadEditStatus on Database {
  Future<bool> hasIncompleteDownload(String from, String comicId) async {
    if (from.trim().isEmpty || comicId.trim().isEmpty) return false;
    final tasks = await downloadTasks.listByComicId(comicId.trim());
    return tasks.any(
      (task) =>
          (!task.isCompleted || task.isDownloading) &&
          (task.taskInfo == null || task.taskInfo!.from.trim() == from.trim()),
    );
  }
}
