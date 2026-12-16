/// C/S 模式的 [Database] 实现：数据活在 `breeze-server` 上。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// Web 瘦客户端恒用它；原生切到 `AppClientMode.server` 后也用它。
///
/// 设计要点：
/// - 十张用户数据表（收藏 / 历史 / 文件夹 / 链接 / 追更 / 阅读偏好 / 已读章节 /
///   搜索书签 / 搜索订阅 / 用户设置）直接复用服务端的通用集合端点
///   `GET|PUT|DELETE /api/v1/{collection}[/{key}]`；
/// - 插件元数据走 `/api/v1/plugins`；下载库走 `/api/v1/downloads/comics`；
/// - `changes` 由 WebSocket 的 `db.change` 事件驱动（`data.tables` 就是被写过的
///   表名），仓库的 `watch*` 流据此重新拉取；
/// - 浏览器没有 isolate / 文件系统，[runInIsolateWithDb] 与 [runInWorkerWithDb]
///   直接在当前事件循环里执行任务；备份文件读写在本端不支持。
library;

import 'dart:async';
import 'dart:convert';

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/database.dart';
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
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/network/server/remote_database_repositories.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';

/// 远端数据库：把 [Database] 的语义翻译成 `breeze-server` 的 HTTP 调用。
class RemoteDatabase implements Database {
  RemoteDatabase({
    required this.client,
    Stream<List<String>>? dbChangeStream,
    this._ws,
  }) : _rawChanges = dbChangeStream ?? const Stream<List<String>>.empty();

  /// 远端行是"表内一行"，这里统一成 `id → uniqueKey` 的反向索引，
  /// 让 `removeById` / `getById` 这类按 id 的操作仍能工作。
  final Map<int, String> _idIndex = <int, String>{};

  /// 服务端 HTTP 客户端。
  final BreezeServerClient client;

  final BreezeServerWsClient? _ws;
  final Stream<List<String>> _rawChanges;

  bool _closed = false;

  /// 建立连接并打开远端数据库。
  ///
  /// 地址来源见 [resolveServerEndpoint]；失败抛 [RemoteServerUnavailable]，
  /// 由 Web 启动分支展示服务器设置页。
  static Future<RemoteDatabase> open({String? overrideUrl}) async {
    final resolution = await resolveServerEndpoint(overrideUrl: overrideUrl);
    return connect(baseUrl: resolution.baseUrl);
  }

  /// 连接一个已知可用的地址（不再重复探活）。
  static Future<RemoteDatabase> connect({
    required String baseUrl,
    BreezeServerClient? client,
    BreezeServerWsClient? ws,
    bool startWs = true,
  }) async {
    final resolvedClient = client ?? BreezeServerClient(baseUrl: baseUrl);
    final resolvedWs = ws ?? BreezeServerWsClient(baseUrl: baseUrl);
    if (startWs) resolvedWs.start();
    ServerSession.instance.attach(
      baseUrl: baseUrl,
      client: resolvedClient,
      ws: resolvedWs,
    );
    return RemoteDatabase(
      client: resolvedClient,
      dbChangeStream: resolvedWs.dbChangeEvents,
      ws: resolvedWs,
    );
  }

  /// 仅供测试：直接给定客户端与变更流（不探活、不起 WS）。
  RemoteDatabase.clientOnly({
    required this.client,
    Stream<List<String>>? dbChangeStream,
  }) : _ws = null,
       _rawChanges = dbChangeStream ?? const Stream<List<String>>.empty();

  /// 已连接的服务端地址。
  String get baseUrl => client.baseUrl;

  /// 实时事件客户端（未启用时为 null）。
  BreezeServerWsClient? get ws => _ws;

  /// 把服务端返回的一行按 `id → uniqueKey` 记账。
  void rememberId(Map<String, dynamic> row) {
    final id = row['id'];
    final key = row['uniqueKey'] ?? row['uuid'];
    if (id is num && key is String && key.isNotEmpty) {
      _idIndex[id.toInt()] = key;
    }
  }

  /// 已记录的 `id → key` 映射（只读，供仓库按 id 反查）。
  Map<int, String> get idIndex => _idIndex;

  @override
  late final UserSettingRepository userSettings = RemoteUserSettingRepository(
    this,
  );
  @override
  late final PluginRepository plugins = RemotePluginRepository(this);
  @override
  late final UnifiedComicFavoriteRepository favorites =
      RemoteFavoriteRepository(this);
  @override
  late final UnifiedComicHistoryRepository histories = RemoteHistoryRepository(
    this,
  );
  @override
  late final UnifiedComicDownloadRepository downloads =
      RemoteDownloadRepository(this);
  @override
  late final ComicFolderRepository folders = RemoteFolderRepository(this);
  @override
  late final ComicLinkRepository links = RemoteLinkRepository(this);
  @override
  late final ComicFollowRepository follows = RemoteFollowRepository(this);
  @override
  late final ComicReadPreferenceRepository readPreferences =
      RemoteReadPreferenceRepository(this);
  @override
  late final ComicReadChapterRepository readChapters =
      RemoteReadChapterRepository(this);
  @override
  late final ComicChapterReadMarkRepository chapterReadMarks =
      RemoteComicChapterReadMarkRepository(this);
  @override
  late final SearchBookmarkRepository bookmarks =
      RemoteSearchBookmarkRepository(this);
  @override
  late final SearchSubscriptionRepository searchSubscriptions =
      RemoteSearchSubscriptionRepository(this);
  @override
  late final DownloadTaskRepository downloadTasks =
      RemoteDownloadTaskRepository(this);
  @override
  late final LegacyComicRepository legacy = RemoteLegacyComicRepository(this);

  late final Stream<Set<String>> _changes = _rawChanges
      .map((tables) => tables.toSet())
      .asBroadcastStream();

  @override
  Stream<Set<String>> get changes => _changes;

  @override
  Future<UnifiedComicDownload> saveEditedDownload({
    required UnifiedComicDownload original,
    required String chapters,
    required String detailJson,
    String? titleOverride,
    ComicImage? coverOverride,
  }) async {
    throw UnsupportedError('服务端下载记录由 breeze-server 管理，无法编辑本地文件');
  }

  @override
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
  }) async {
    // 服务端没有跨表原子接口，按"先删后写"逐表覆盖；云同步只在原生端发起，
    // Web 端只需要保证语义尽量接近（失败时保留已写入的部分并向上抛错）。
    await _replaceCollection<ComicFolder>(
      ServerCollections.folders,
      folders,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<ComicLink>(
      ServerCollections.links,
      links,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<UnifiedComicFavorite>(
      ServerCollections.favorites,
      favorites,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<UnifiedComicHistory>(
      ServerCollections.histories,
      histories,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<ComicFollow>(
      ServerCollections.follows,
      follows,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await this.chapterReadMarks.removeAll();
    if (chapterReadMarks.isNotEmpty) {
      await this.chapterReadMarks.putMany(chapterReadMarks);
    }
    await _replaceCollection<SearchSubscription>(
      ServerCollections.searchSubscriptions,
      searchSubscriptions,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<ComicReadPreference>(
      ServerCollections.readPreferences,
      readPreferences,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
    await _replaceCollection<ComicReadChapter>(
      ServerCollections.readChapters,
      readChapters,
      toJson: (value) => value.toJson(),
      keyOf: (value) => value.uniqueKey,
    );
  }

  Future<void> _replaceCollection<T>(
    String collection,
    List<T> values, {
    required Map<String, dynamic> Function(T value) toJson,
    required String Function(T value) keyOf,
  }) async {
    final existing = await client.listCollection(
      collection,
      includeDeleted: true,
    );
    for (final row in existing) {
      final key = (row['uniqueKey'] ?? row['id'])?.toString() ?? '';
      if (key.isEmpty) continue;
      await client.deleteCollectionItem(collection, key);
    }
    for (final value in values) {
      await client.putCollectionItem(collection, keyOf(value), toJson(value));
    }
  }

  @override
  Future<String> collectAllDataJson({
    bool removeIds = false,
    bool includeDownloadFolders = true,
  }) async {
    // Web 端只做"按表导出"，与原生 Rust 侧的全库导出保持一致的顶层键名。
    final result = <String, Object?>{};
    const collections = <String, String>{
      ServerCollections.favorites: 'favorite',
      ServerCollections.histories: 'history',
      ServerCollections.folders: 'folder',
      ServerCollections.links: 'link',
      ServerCollections.follows: 'follow',
      ServerCollections.readPreferences: 'readPreference',
      ServerCollections.readChapters: 'readChapter',
      ServerCollections.searchBookmarks: 'searchBookmark',
      ServerCollections.searchSubscriptions: 'searchSubscription',
    };
    for (final entry in collections.entries) {
      final rows = await client.listCollection(entry.key, includeDeleted: true);
      result[entry.value] = <Map<String, dynamic>>[
        for (final row in rows)
          if (removeIds)
            (Map<String, dynamic>.from(row)..remove('id'))
          else
            row,
      ];
    }
    if (includeDownloadFolders) {
      final comics = await client.listDownloadedComics(limit: 2000);
      result['download'] = <Map<String, dynamic>>[
        for (final comic in comics)
          <String, dynamic>{
            'source': comic.source,
            'comicId': comic.comicId,
            'title': comic.title,
            'downloadedAt': comic.downloadedAtMs,
          },
      ];
    }
    final setting = await userSettings.get();
    if (setting != null) {
      result['userSetting'] = setting.toJson();
    }
    return jsonEncode(result);
  }

  @override
  Future<void> writeAllDataJsonFileAsync(
    String path, {
    bool removeIds = false,
    bool includeDownloadFolders = true,
  }) {
    throw UnsupportedError('Web 端不支持写本地备份文件；请在服务端或原生客户端导出数据');
  }

  @override
  Future<GlobalSettingState?> restoreBackupData({
    required String? dataJsonPath,
    required bool includeDownloads,
    required String deviceId,
  }) {
    throw UnsupportedError('Web 端不支持从本地备份文件恢复数据');
  }

  @override
  Future<R> runInIsolateWithDb<R>(
    FutureOr<R> Function(Database db) task,
  ) async {
    // 浏览器没有 isolate：直接在事件循环里执行，语义与原生一致但不再并行。
    return task(this);
  }

  @override
  Future<R> runInWorkerWithDb<R>(FutureOr<R> Function(Database db) task) async {
    return task(this);
  }

  @override
  Future<String> savePluginConfigValueJson(
    String pluginName,
    String key,
    String valueJson,
  ) async {
    final config = await client.getPluginConfig(pluginName);
    config[key] = _decodeJson(valueJson);
    await client.putPluginConfig(pluginName, config);
    return valueJson;
  }

  @override
  Future<String> loadPluginConfigValueJson(
    String pluginName,
    String key,
    String fallbackJson,
  ) async {
    try {
      final config = await client.getPluginConfig(pluginName);
      if (!config.containsKey(key)) return fallbackJson;
      return jsonEncode(config[key]);
    } catch (_) {
      return fallbackJson;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final ws = _ws;
    if (ws != null) {
      await ws.dispose();
    }
    if (identical(ServerSession.instance.client, client)) {
      await ServerSession.instance.disconnect();
    }
    client.close();
  }

  static Object? _decodeJson(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } catch (_) {
      return text;
    }
  }
}
