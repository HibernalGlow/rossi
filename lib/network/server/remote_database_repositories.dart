/// [RemoteDatabase] 的领域仓库实现：把仓库接口翻译成 `breeze-server` 的 HTTP 调用。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 约定：
/// - 模型的 `toJson()` 就是数据库列形状（`versionVectorJson` / `overridesJson` /
///   `externJson` 等都在 `lib/object_box/model.dart` 里用 `@JsonKey(name:)` 对齐），
///   因此写入前只需要去掉 `id`（服务端列白名单不含它，主键走 URL）；
/// - 服务端行是 `SELECT *`，`:id` 也会返回，所以按 id 的接口能从行里反查；
/// - `watch*` 流由 WebSocket 的 `db.change` 事件驱动：命中表名就重新拉一次。
library;

import 'dart:async';
import 'dart:convert';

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
import 'package:zephyr/network/server/remote_database.dart';
import 'package:zephyr/object_box/model.dart';

/// 服务端列表默认分页上限（`breeze-server` 最大 2000）。
const int _kPageSize = 2000;

/// 一次通用集合读写。
class _Collection<T> {
  _Collection(
    this.db, {
    required this.route,
    required this.table,
    required this.fromJson,
    required this.toJson,
    required this.keyOf,
  });

  final RemoteDatabase db;
  final String route;

  /// SQLite 表名：`db.change` 事件里出现的名字。
  final String table;
  final T Function(Map<String, dynamic> json) fromJson;
  final Map<String, dynamic> Function(T value) toJson;
  final String Function(T value) keyOf;

  BreezeServerClient get client => db.client;

  List<T> _decode(List<Map<String, dynamic>> rows) {
    for (final row in rows) {
      db.rememberId(row);
    }
    return <T>[for (final row in rows) fromJson(row)];
  }

  Future<List<T>> list({
    bool includeDeleted = false,
    int limit = _kPageSize,
    int? offset,
  }) async {
    final rows = await client.listCollection(
      route,
      includeDeleted: includeDeleted,
      limit: limit,
      offset: offset,
    );
    return _decode(rows);
  }

  Future<T?> getByKey(String key) async {
    if (key.trim().isEmpty) return null;
    final row = await client.getCollectionItem(route, key.trim());
    if (row == null) return null;
    db.rememberId(row);
    return fromJson(row);
  }

  Future<T?> getById(int id) async {
    final key = db.idIndex[id];
    if (key != null) return getByKey(key);
    final rows = await list(includeDeleted: true);
    for (final row in rows) {
      // 反查失败时按 id 扫一遍（服务端行里带 id）。
      final raw = toJson(row);
      if (raw['id'] == id) return row;
    }
    return null;
  }

  Future<int> put(T value) async {
    await client.putCollectionItem(route, keyOf(value), _payload(value));
    return 1;
  }

  Future<List<int>> putMany(List<T> values) async {
    final out = <int>[];
    for (final value in values) {
      out.add(await put(value));
    }
    return out;
  }

  Future<int> deleteByKey(String key) async {
    if (key.trim().isEmpty) return 0;
    return await client.deleteCollectionItem(route, key.trim()) ? 1 : 0;
  }

  Future<int> deleteByKeys(Iterable<String> keys) async {
    var removed = 0;
    for (final key in keys) {
      removed += await deleteByKey(key);
    }
    return removed;
  }

  Future<int> removeById(int id) async {
    final key = db.idIndex[id];
    if (key != null) return deleteByKey(key);
    final model = await getById(id);
    if (model == null) return 0;
    return deleteByKey(keyOf(model));
  }

  Future<int> removeAll() async {
    final rows = await client.listCollection(
      route,
      includeDeleted: true,
      limit: _kPageSize,
    );
    var removed = 0;
    for (final row in rows) {
      final key = (row['uniqueKey'] ?? row['id'])?.toString() ?? '';
      if (key.isEmpty) continue;
      if (await client.deleteCollectionItem(route, key)) removed += 1;
    }
    return removed;
  }

  /// 变更驱动：先给一份当前数据，之后每次 `db.change` 命中 [table] 再拉一次。
  Stream<List<T>> watch({bool includeDeleted = false, int limit = _kPageSize}) {
    return () async* {
      yield await list(includeDeleted: includeDeleted, limit: limit);
      await for (final tables in db.changes) {
        if (!tables.contains(table)) continue;
        yield await list(includeDeleted: includeDeleted, limit: limit);
      }
    }().asBroadcastStream();
  }

  Map<String, dynamic> _payload(T value) {
    final payload = Map<String, dynamic>.from(toJson(value));
    payload.remove('id');
    return payload;
  }
}

int _descending(int a, int b) => b.compareTo(a);

List<T> _sortedByCreatedAt<T>(
  List<T> values, {
  required int Function(T value) createdAt,
  required bool ascending,
}) {
  final sorted = List<T>.of(values)
    ..sort(
      (a, b) => ascending
          ? createdAt(a).compareTo(createdAt(b))
          : _descending(createdAt(a), createdAt(b)),
    );
  return sorted;
}

bool _isRootFolder(String? parentSyncId) =>
    parentSyncId == null || parentSyncId.isEmpty;

// ---------------------------------------------------------------- 用户设置

class RemoteUserSettingRepository implements UserSettingRepository {
  RemoteUserSettingRepository(this.db);

  final RemoteDatabase db;

  static const String route = ServerCollections.settings;
  static const String _rowKey = '1';

  BreezeServerClient get client => db.client;

  @override
  Future<UserSetting?> get() async {
    final row = await client.getCollectionItem(route, _rowKey);
    return row == null ? null : UserSetting.fromJson(row);
  }

  @override
  Future<UserSetting> getOrCreate() async => await get() ?? UserSetting(id: 1);

  @override
  Future<void> put(UserSetting setting) async {
    final payload = Map<String, dynamic>.from(setting.toJson())
      ..remove('id')
      ..['id'] = setting.id == 0 ? int.parse(_rowKey) : setting.id;
    await client.putCollectionItem(route, _rowKey, payload);
  }

  @override
  Future<String?> getGlobalSettingData() async =>
      (await get())?.globalSettingData;

  @override
  Future<void> putGlobalSettingData(String data) async {
    final setting = await getOrCreate();
    setting.globalSettingData = data;
    await put(setting);
  }
}

// ---------------------------------------------------------------- 插件

class RemotePluginRepository implements PluginRepository {
  RemotePluginRepository(this.db);

  final RemoteDatabase db;

  BreezeServerClient get client => db.client;

  Future<List<ServerPluginInfo>> _infos({bool includeDeleted = false}) =>
      client.listPlugins(includeDeleted: includeDeleted);

  PluginInfo _toPluginInfo(ServerPluginInfo info, {String script = ''}) {
    return PluginInfo(
      id: info.id,
      uuid: info.uuid,
      version: info.version,
      originScript: script,
      scriptUpdatedAt: info.scriptUpdatedAtMs,
      lastLoadSuccess: info.lastLoadSuccess,
      lastLoadError: info.lastLoadError,
      insertedAt: DateTime.fromMillisecondsSinceEpoch(info.insertedAtMs),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(info.updatedAtMs),
      isEnabled: info.isEnabled,
      isDeleted: info.isDeleted,
      deletedAt: info.isDeleted
          ? DateTime.fromMillisecondsSinceEpoch(info.updatedAtMs)
          : null,
      sortOrder: info.sortOrder,
      debug: info.debug,
      debugUrl: info.debugUrl,
      getInfoJson: info.infoJson,
    );
  }

  @override
  Future<List<PluginInfo>> listInfos() async {
    final infos = await _infos();
    for (final info in infos) {
      db.rememberId(<String, dynamic>{'id': info.id, 'uniqueKey': info.uuid});
    }
    return <PluginInfo>[for (final info in infos) _toPluginInfo(info)];
  }

  @override
  Future<List<PluginInfo>> listInfosWithScripts() async {
    // 脚本正文只存在服务端：这里保持 originScript 为空串，
    // 调用方的 `getScriptByUuid` 在 Web 上也拿不到脚本。
    return listInfos();
  }

  @override
  Future<PluginInfo?> getInfoById(int id) async {
    for (final info in await _infos(includeDeleted: true)) {
      if (info.id == id) return _toPluginInfo(info);
    }
    return null;
  }

  @override
  Future<PluginInfo?> getInfoByUuid(String uuid) async {
    for (final info in await _infos(includeDeleted: true)) {
      if (info.uuid == uuid) return _toPluginInfo(info);
    }
    return null;
  }

  @override
  Future<PluginInfo?> getInfoWithScriptByUuid(String uuid) async =>
      getInfoByUuid(uuid);

  @override
  Future<String> getScriptByUuid(String uuid) async {
    // 脚本由服务端持有；Web 端的插件调用全部转发 `/plugins/{uuid}/call`。
    return '';
  }

  @override
  Future<String> getScriptRevisionByUuid(String uuid) async {
    for (final info in await _infos(includeDeleted: true)) {
      if (info.uuid != uuid) continue;
      final revision = info.scriptRevision.trim();
      return revision.isEmpty ? '${info.updatedAtMs}' : revision;
    }
    return '';
  }

  @override
  Future<List<PluginInfo>> listDeletedInfos() async {
    final infos = await _infos(includeDeleted: true);
    return <PluginInfo>[
      for (final info in infos.where((item) => item.isDeleted))
        _toPluginInfo(info),
    ];
  }

  @override
  Future<int> putInfo(PluginInfo value) => _install(value, value.originScript);

  @override
  Future<int> putInfoWithScript(PluginInfo value) =>
      _install(value, value.originScript);

  @override
  Future<List<int>> putInfos(List<PluginInfo> values) async => <int>[
    for (final value in values) await putInfo(value),
  ];

  @override
  Future<List<int>> putInfosWithScripts(List<PluginInfo> values) async => <int>[
    for (final value in values) await putInfoWithScript(value),
  ];

  Future<int> _install(PluginInfo value, String script) async {
    final info = await client.installPlugin(
      uuid: value.uuid,
      script: script,
      version: value.version,
      debug: value.debug,
      debugUrl: value.debugUrl,
    );
    value.id = info.id;
    return 1;
  }

  @override
  Future<int> putScript(String uuid, String originScript) async {
    await client.installPlugin(uuid: uuid, script: originScript);
    return 1;
  }

  @override
  Future<int> removeScriptByUuid(String uuid) async {
    // 服务端没有"只删脚本"的端点：撤销脚本等于停用插件运行，直接返回未变更。
    return 0;
  }

  @override
  Future<int> removeInfoById(int id) async {
    final info = await getInfoById(id);
    if (info == null) return 0;
    return await client.deletePlugin(info.uuid) ? 1 : 0;
  }

  @override
  Future<int> removeInfosByIds(List<int> ids) async {
    var removed = 0;
    for (final id in ids) {
      removed += await removeInfoById(id);
    }
    return removed;
  }

  @override
  Future<int> removeAllInfos() async {
    final infos = await _infos();
    var removed = 0;
    for (final info in infos) {
      if (await client.deletePlugin(info.uuid)) removed += 1;
    }
    return removed;
  }

  @override
  Future<List<PluginConfig>> listConfigs() async {
    final infos = await _infos();
    final configs = <PluginConfig>[];
    for (final info in infos) {
      final config = await client.getPluginConfig(info.uuid);
      configs.add(
        PluginConfig(id: info.id, name: info.uuid, config: jsonEncode(config)),
      );
    }
    return configs;
  }

  @override
  Future<PluginConfig?> getConfigById(int id) async {
    final info = await getInfoById(id);
    if (info == null) return null;
    return getConfigByName(info.uuid);
  }

  @override
  Future<PluginConfig?> getConfigByName(String name) async {
    final config = await client.getPluginConfig(name);
    return PluginConfig(name: name, config: jsonEncode(config));
  }

  @override
  Future<int> putConfig(PluginConfig value) async {
    await client.putPluginConfig(value.name, _decodeConfig(value.config));
    return 1;
  }

  @override
  Future<List<int>> putConfigs(List<PluginConfig> values) async => <int>[
    for (final value in values) await putConfig(value),
  ];

  @override
  Future<int> removeConfigByIds(List<int> ids) async {
    var removed = 0;
    for (final id in ids) {
      final info = await getInfoById(id);
      if (info == null) continue;
      await client.putPluginConfig(info.uuid, const <String, dynamic>{});
      removed += 1;
    }
    return removed;
  }

  @override
  Future<int> removeConfigByName(String name) async {
    await client.putPluginConfig(name, const <String, dynamic>{});
    return 1;
  }

  @override
  Future<int> removeAllConfigs() async {
    final infos = await _infos();
    for (final info in infos) {
      await client.putPluginConfig(info.uuid, const <String, dynamic>{});
    }
    return infos.length;
  }

  static Map<String, dynamic> _decodeConfig(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(text);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    } catch (_) {
      return const <String, dynamic>{};
    }
  }
}

// ---------------------------------------------------------------- 收藏

class RemoteFavoriteRepository implements UnifiedComicFavoriteRepository {
  RemoteFavoriteRepository(this.db) : _collection = _build(db);

  static _Collection<UnifiedComicFavorite> _build(RemoteDatabase db) =>
      _Collection<UnifiedComicFavorite>(
        db,
        route: ServerCollections.favorites,
        table: UnifiedComicFavoriteRepository.table,
        fromJson: UnifiedComicFavorite.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<UnifiedComicFavorite> _collection;

  @override
  Future<UnifiedComicFavorite?> getById(int id) => _collection.getById(id);

  @override
  Future<UnifiedComicFavorite?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<UnifiedComicFavorite>> getByKeys(List<String> uniqueKeys) async {
    if (uniqueKeys.isEmpty) return const <UnifiedComicFavorite>[];
    final keys = uniqueKeys.toSet();
    final rows = await _collection.list(includeDeleted: true);
    return <UnifiedComicFavorite>[
      for (final row in rows)
        if (keys.contains(row.uniqueKey)) row,
    ];
  }

  @override
  Future<List<UnifiedComicFavorite>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<List<String>> listKeysBySource(String source) async {
    final rows = await _collection.list(includeDeleted: true);
    return <String>[
      for (final row in rows)
        if (row.source == source) row.uniqueKey,
    ];
  }

  @override
  Future<List<UnifiedComicFavorite>> listActive() async {
    final rows = await _collection.list();
    return <UnifiedComicFavorite>[
      for (final row in rows)
        if (!row.deleted) row,
    ];
  }

  @override
  Future<List<String>> listActiveKeys() async => <String>[
    for (final row in await listActive()) row.uniqueKey,
  ];

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(UnifiedComicFavorite value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<UnifiedComicFavorite> values) =>
      _collection.putMany(values);

  @override
  Future<int> markDeletedByKey(String uniqueKey) =>
      _collection.deleteByKey(uniqueKey);

  @override
  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys) =>
      _collection.deleteByKeys(uniqueKeys);

  @override
  Future<int> removeById(int id) => _collection.removeById(id);

  @override
  Future<int> removeAll() => _collection.removeAll();

  @override
  Stream<List<UnifiedComicFavorite>> watchActive() => _collection.watch().map(
    (rows) => <UnifiedComicFavorite>[
      for (final row in rows)
        if (!row.deleted) row,
    ],
  );

  @override
  Stream<Set<String>> watchActiveKeys() => watchActive().map(
    (rows) => <String>{for (final row in rows) row.uniqueKey},
  );
}

// ---------------------------------------------------------------- 历史

class RemoteHistoryRepository implements UnifiedComicHistoryRepository {
  RemoteHistoryRepository(this.db) : _collection = _build(db);

  static _Collection<UnifiedComicHistory> _build(RemoteDatabase db) =>
      _Collection<UnifiedComicHistory>(
        db,
        route: ServerCollections.histories,
        table: UnifiedComicHistoryRepository.table,
        fromJson: UnifiedComicHistory.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<UnifiedComicHistory> _collection;

  @override
  Future<UnifiedComicHistory?> getById(int id) => _collection.getById(id);

  @override
  Future<UnifiedComicHistory?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<UnifiedComicHistory>> getByKeys(List<String> uniqueKeys) async {
    if (uniqueKeys.isEmpty) return const <UnifiedComicHistory>[];
    final keys = uniqueKeys.toSet();
    final rows = await _collection.list(includeDeleted: true);
    return <UnifiedComicHistory>[
      for (final row in rows)
        if (keys.contains(row.uniqueKey)) row,
    ];
  }

  @override
  Future<List<UnifiedComicHistory>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<List<String>> listKeysBySource(String source) async {
    final rows = await _collection.list(includeDeleted: true);
    return <String>[
      for (final row in rows)
        if (row.source == source) row.uniqueKey,
    ];
  }

  @override
  Future<List<UnifiedComicHistory>> listActive({
    bool ascending = false,
    int? limit,
    int? offset,
  }) async {
    final rows = <UnifiedComicHistory>[
      for (final row in await _collection.list())
        if (!row.deleted) row,
    ];
    rows.sort(
      (a, b) => ascending
          ? a.lastReadAt.compareTo(b.lastReadAt)
          : b.lastReadAt.compareTo(a.lastReadAt),
    );
    final start = offset ?? 0;
    if (start >= rows.length) return const <UnifiedComicHistory>[];
    final end = limit == null
        ? rows.length
        : (start + limit).clamp(0, rows.length);
    return rows.sublist(start, end);
  }

  @override
  Future<List<UnifiedComicHistory>> listActiveInWorker() => listActive();

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(UnifiedComicHistory value) => _collection.put(value);

  @override
  Future<int> putInWorker(UnifiedComicHistory value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<UnifiedComicHistory> values) =>
      _collection.putMany(values);

  @override
  Future<int> markDeletedByKey(String uniqueKey) =>
      _collection.deleteByKey(uniqueKey);

  @override
  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys) =>
      _collection.deleteByKeys(uniqueKeys);

  @override
  Future<int> removeById(int id) => _collection.removeById(id);

  @override
  Future<int> removeAll() => _collection.removeAll();

  @override
  Stream<List<UnifiedComicHistory>> watchActive({bool ascending = false}) =>
      _collection.watch().map((rows) {
        final active =
            <UnifiedComicHistory>[
              for (final row in rows)
                if (!row.deleted) row,
            ]..sort(
              (a, b) => ascending
                  ? a.lastReadAt.compareTo(b.lastReadAt)
                  : b.lastReadAt.compareTo(a.lastReadAt),
            );
        return active;
      });
}

// ---------------------------------------------------------------- 下载库

/// 服务端下载库 → `UnifiedComicDownload`。
///
/// `breeze-server` 的 `/downloads/comics` 是轻量列表（不带 `chapters` /
/// `detailJson`），详情接口给的是章节摘要。Web 端阅读器拿不到逐页图片信息，
/// 图片改为由 `picture.dart` 的 Web 分支直接走服务端资产地址。
class RemoteDownloadRepository implements UnifiedComicDownloadRepository {
  RemoteDownloadRepository(this.db);

  final RemoteDatabase db;

  BreezeServerClient get client => db.client;

  UnifiedComicDownload _toModel(ServerDownloadedComic comic) {
    final chapters = <Map<String, dynamic>>[
      for (final chapter in comic.chapters)
        <String, dynamic>{
          'key': chapter.key,
          'title': chapter.title,
          'order': chapter.order,
          'pageCount': chapter.pageCount,
        },
    ];
    return UnifiedComicDownload.fromJson(<String, dynamic>{
      'source': comic.source,
      'comicId': comic.comicId,
      'uniqueKey': comic.uniqueKey,
      'title': comic.title,
      'description': comic.description,
      'cover': comic.cover,
      'creator': comic.creator,
      'titleMeta': comic.titleMeta,
      'metadata': comic.metadata,
      'totalViews': comic.totalViews,
      'totalLikes': comic.totalLikes,
      'totalComments': comic.totalComments,
      'isFavourite': comic.isFavourite,
      'isLiked': comic.isLiked,
      'allowComment': comic.allowComment,
      'allowLike': comic.allowLike,
      'allowFavorite': comic.allowFavorite,
      'allowDownload': comic.allowDownload,
      'chapters': jsonEncode(chapters),
      'detailJson': '',
      'storageRoot': comic.storageRoot,
      'createdAt': comic.createdAtMs,
      'updatedAt': comic.updatedAtMs,
      'downloadedAt': comic.downloadedAtMs,
      'deleted': false,
      'schemaVersion': 0,
    });
  }

  Future<List<UnifiedComicDownload>> _all() async {
    final comics = await client.listDownloadedComics(limit: _kPageSize);
    return <UnifiedComicDownload>[for (final comic in comics) _toModel(comic)];
  }

  Future<ServerDownloadedComic?> _find(String source, String comicId) =>
      client.getDownloadedComic(source, comicId);

  @override
  Future<UnifiedComicDownload?> getById(int id) async => null;

  @override
  Future<UnifiedComicDownload?> getByKey(String uniqueKey) async {
    final parts = _splitKey(uniqueKey);
    if (parts == null) return null;
    final comic = await _find(parts.$1, parts.$2);
    return comic == null ? null : _toModel(comic);
  }

  @override
  Future<List<UnifiedComicDownload>> getByKeys(List<String> uniqueKeys) async {
    if (uniqueKeys.isEmpty) return const <UnifiedComicDownload>[];
    final wanted = uniqueKeys.toSet();
    final rows = await _all();
    return <UnifiedComicDownload>[
      for (final row in rows)
        if (wanted.contains(row.uniqueKey)) row,
    ];
  }

  @override
  Future<String?> getChaptersJson(String uniqueKey) async =>
      (await getByKey(uniqueKey))?.chapters;

  @override
  Future<String?> getDetailJson(String uniqueKey) async =>
      (await getByKey(uniqueKey))?.detailJson;

  @override
  Future<({String chapters, String detailJson})?> getChapterPayload(
    String uniqueKey,
  ) async {
    final row = await getByKey(uniqueKey);
    if (row == null) return null;
    return (chapters: row.chapters, detailJson: row.detailJson);
  }

  @override
  Future<List<UnifiedComicDownload>> getShelfByKeys(List<String> uniqueKeys) =>
      getByKeys(uniqueKeys);

  @override
  Future<UnifiedComicDownload?> getFirstByComicId(String comicId) async {
    final rows = await _all();
    for (final row in rows) {
      if (row.comicId == comicId) return row;
    }
    return null;
  }

  @override
  Future<List<UnifiedComicDownload>> getAll() => _all();

  @override
  Future<List<String>> listKeysBySource(String source) async {
    final rows = await _all();
    return <String>[
      for (final row in rows)
        if (row.source == source) row.uniqueKey,
    ];
  }

  @override
  Future<String?> getActiveStorageRoot(String uniqueKey) async {
    final value = await getByKey(uniqueKey);
    if (value == null || value.deleted) return null;
    return value.storageRoot;
  }

  @override
  Future<List<String>> listActiveSources() async {
    final rows = await _all();
    final sources = <String>{};
    for (final row in rows) {
      final source = row.source.trim();
      if (source.isNotEmpty) sources.add(source);
    }
    return sources.toList();
  }

  @override
  Stream<bool> watchExists(String uniqueKey) async* {
    yield (await getByKey(uniqueKey)) != null;
    yield* db.changes
        .where(
          (tables) => tables.contains(UnifiedComicDownloadRepository.table),
        )
        .asyncMap((_) async => (await getByKey(uniqueKey)) != null);
  }

  @override
  Future<List<UnifiedComicDownload>> listActive() => _all();

  @override
  Future<int> count() async => (await _all()).length;

  @override
  Future<int> put(UnifiedComicDownload value) {
    throw UnsupportedError('Web 端的下载记录由 breeze-server 负责写入');
  }

  @override
  Future<List<int>> putMany(List<UnifiedComicDownload> values) {
    throw UnsupportedError('Web 端的下载记录由 breeze-server 负责写入');
  }

  @override
  Future<int> removeById(int id) async => 0;

  @override
  Future<int> removeAll() async => 0;

  static (String, String)? _splitKey(String uniqueKey) {
    final index = uniqueKey.indexOf(':');
    if (index <= 0 || index >= uniqueKey.length - 1) return null;
    return (uniqueKey.substring(0, index), uniqueKey.substring(index + 1));
  }
}

// ---------------------------------------------------------------- 文件夹

class RemoteFolderRepository implements ComicFolderRepository {
  RemoteFolderRepository(this.db) : _collection = _build(db);

  static _Collection<ComicFolder> _build(RemoteDatabase db) =>
      _Collection<ComicFolder>(
        db,
        route: ServerCollections.folders,
        table: ComicFolderRepository.table,
        fromJson: ComicFolder.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<ComicFolder> _collection;

  @override
  Future<ComicFolder?> getById(int id) => _collection.getById(id);

  @override
  Future<ComicFolder?> getByUniqueKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<ComicFolder?> getBySyncId(String syncId) async {
    for (final folder in await getAll()) {
      if (folder.syncId == syncId) return folder;
    }
    return null;
  }

  @override
  Future<List<ComicFolder>> getAll() => _collection.list(includeDeleted: true);

  @override
  Future<List<ComicFolder>> listByType(
    String typeData, {
    bool ascending = true,
  }) async {
    final rows = <ComicFolder>[
      for (final row in await getAll())
        if (row.typeData == typeData) row,
    ];
    return _sortedByCreatedAt<ComicFolder>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicFolder>> listChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = true,
  }) async {
    final rows = <ComicFolder>[
      for (final row in await getAll())
        if (row.typeData == typeData &&
            (_isRootFolder(parentSyncId)
                ? _isRootFolder(row.parentSyncId)
                : row.parentSyncId == parentSyncId))
          row,
    ];
    return _sortedByCreatedAt<ComicFolder>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicFolder>> listActiveByType(
    String typeData, {
    bool ascending = false,
  }) async {
    final rows = <ComicFolder>[
      for (final row in await _collection.list())
        if (row.typeData == typeData && row.deletedAt == null) row,
    ];
    return _sortedActiveFolders(rows, ascending: ascending);
  }

  @override
  Future<List<ComicFolder>> listActiveChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = false,
  }) async {
    final rows = <ComicFolder>[
      for (final row in await _collection.list())
        if (row.typeData == typeData &&
            row.deletedAt == null &&
            (_isRootFolder(parentSyncId)
                ? _isRootFolder(row.parentSyncId)
                : row.parentSyncId == parentSyncId))
          row,
    ];
    return _sortedActiveFolders(rows, ascending: ascending);
  }

  static List<ComicFolder> _sortedActiveFolders(
    List<ComicFolder> rows, {
    required bool ascending,
  }) {
    final sorted = List<ComicFolder>.from(rows);
    sorted.sort((a, b) {
      final aOrder = a.sortOrder;
      final bOrder = b.sortOrder;
      if (aOrder != null && bOrder != null && aOrder != bOrder) {
        return aOrder.compareTo(bOrder);
      }
      if (aOrder != null && bOrder == null) return -1;
      if (aOrder == null && bOrder != null) return 1;
      final created = ascending
          ? a.createdAt.compareTo(b.createdAt)
          : b.createdAt.compareTo(a.createdAt);
      if (created != 0) return created;
      return ascending ? a.id.compareTo(b.id) : b.id.compareTo(a.id);
    });
    return sorted;
  }

  @override
  Future<List<ComicFolder>> listBySyncIds(List<String> syncIds) async {
    if (syncIds.isEmpty) return const <ComicFolder>[];
    final wanted = syncIds.toSet();
    final rows = await getAll();
    return <ComicFolder>[
      for (final row in rows)
        if (wanted.contains(row.syncId)) row,
    ];
  }

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(ComicFolder value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<ComicFolder> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeById(int id) => _collection.removeById(id);

  @override
  Future<int> removeByType(String typeData) async {
    final rows = <String>[
      for (final row in await getAll())
        if (row.typeData == typeData) row.uniqueKey,
    ];
    return _collection.deleteByKeys(rows);
  }

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 链接

class RemoteLinkRepository implements ComicLinkRepository {
  RemoteLinkRepository(this.db) : _collection = _build(db);

  static _Collection<ComicLink> _build(RemoteDatabase db) =>
      _Collection<ComicLink>(
        db,
        route: ServerCollections.links,
        table: ComicLinkRepository.table,
        fromJson: ComicLink.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<ComicLink> _collection;

  bool _matchesFolder(ComicLink link, String? folderSyncId) =>
      _isRootFolder(folderSyncId)
      ? _isRootFolder(link.folderSyncId)
      : link.folderSyncId == folderSyncId;

  @override
  Future<ComicLink?> getById(int id) => _collection.getById(id);

  @override
  Future<ComicLink?> getByUniqueKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<ComicLink>> getAll() => _collection.list(includeDeleted: true);

  @override
  Future<List<ComicLink>> listByType(
    String typeData, {
    bool ascending = true,
  }) async {
    final rows = <ComicLink>[
      for (final row in await getAll())
        if (row.typeData == typeData) row,
    ];
    return _sortedByCreatedAt<ComicLink>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicLink>> listByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = true,
  }) async {
    final rows = <ComicLink>[
      for (final row in await getAll())
        if (row.typeData == typeData && _matchesFolder(row, folderSyncId)) row,
    ];
    return _sortedByCreatedAt<ComicLink>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicLink>> listActiveByType(
    String typeData, {
    bool ascending = false,
  }) async {
    final rows = <ComicLink>[
      for (final row in await _collection.list())
        if (row.typeData == typeData && row.deletedAt == null) row,
    ];
    return _sortedByCreatedAt<ComicLink>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicLink>> listActiveByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = false,
  }) async {
    final rows = <ComicLink>[
      for (final row in await _collection.list())
        if (row.typeData == typeData &&
            row.deletedAt == null &&
            _matchesFolder(row, folderSyncId))
          row,
    ];
    return _sortedByCreatedAt<ComicLink>(
      rows,
      createdAt: (value) => value.createdAt,
      ascending: ascending,
    );
  }

  @override
  Future<List<ComicLink>> listShelfLinks({
    required String typeData,
    String? folderSyncId,
    bool allFolders = false,
    String sort = 'dd',
    int offset = 0,
    int limit = 200,
  }) async {
    final rows = <ComicLink>[
      for (final row in await _collection.list())
        if (row.typeData == typeData &&
            row.deletedAt == null &&
            (allFolders || _matchesFolder(row, folderSyncId)))
          row,
    ];
    switch (sort) {
      case 'da':
        rows.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      default:
        rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    if (offset >= rows.length) return const <ComicLink>[];
    final end = (offset + limit).clamp(0, rows.length);
    return rows.sublist(offset, end);
  }

  @override
  Future<Map<String, int>> countActiveByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  }) async {
    final wanted = sources.toSet();
    final counts = <String, int>{};
    for (final link in await _collection.list()) {
      if (link.typeData != typeData || link.deletedAt != null) continue;
      if (wanted.isNotEmpty && !wanted.contains(_sourceOf(link))) continue;
      final folder = link.folderSyncId ?? '';
      counts[folder] = (counts[folder] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Future<Map<String, String>> latestComicKeyByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  }) async {
    final wanted = sources.toSet();
    final latest = <String, ComicLink>{};
    for (final link in await _collection.list()) {
      if (link.typeData != typeData || link.deletedAt != null) continue;
      if (wanted.isNotEmpty && !wanted.contains(_sourceOf(link))) continue;
      final folder = link.folderSyncId ?? '';
      final current = latest[folder];
      if (current == null || link.createdAt > current.createdAt) {
        latest[folder] = link;
      }
    }
    return <String, String>{
      for (final entry in latest.entries) entry.key: entry.value.comicUniqueKey,
    };
  }

  @override
  Future<List<ComicLink>> listActiveByComic(
    String comicUniqueKey,
    String typeData,
  ) async {
    final rows = await _collection.list();
    return <ComicLink>[
      for (final row in rows)
        if (row.comicUniqueKey == comicUniqueKey &&
            row.typeData == typeData &&
            row.deletedAt == null)
          row,
    ];
  }

  @override
  Future<List<ComicLink>> listByComic(
    String comicUniqueKey, {
    String? typeData,
  }) async {
    final rows = await getAll();
    return <ComicLink>[
      for (final row in rows)
        if (row.comicUniqueKey == comicUniqueKey &&
            (typeData == null || row.typeData == typeData))
          row,
    ];
  }

  @override
  Future<List<ComicLink>> listByFolderSyncIds(
    List<String> syncIds, {
    String? typeData,
  }) async {
    if (syncIds.isEmpty) return const <ComicLink>[];
    final wanted = syncIds.toSet();
    final rows = await getAll();
    return <ComicLink>[
      for (final row in rows)
        if (wanted.contains(row.folderSyncId) &&
            (typeData == null || row.typeData == typeData))
          row,
    ];
  }

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(ComicLink value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<ComicLink> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeById(int id) => _collection.removeById(id);

  @override
  Future<int> removeByType(String typeData) async {
    final keys = <String>[
      for (final row in await getAll())
        if (row.typeData == typeData) row.uniqueKey,
    ];
    return _collection.deleteByKeys(keys);
  }

  @override
  Future<int> removeAll() => _collection.removeAll();

  /// `comicUniqueKey` 形如 `source:comicId`，来源前缀用 `:` 切分。
  static String _sourceOf(ComicLink link) {
    final key = link.comicUniqueKey;
    final index = key.indexOf(':');
    return index <= 0 ? key : key.substring(0, index);
  }
}

// ---------------------------------------------------------------- 追更

class RemoteFollowRepository implements ComicFollowRepository {
  RemoteFollowRepository(this.db) : _collection = _build(db);

  static _Collection<ComicFollow> _build(RemoteDatabase db) =>
      _Collection<ComicFollow>(
        db,
        route: ServerCollections.follows,
        table: ComicFollowRepository.table,
        fromJson: ComicFollow.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<ComicFollow> _collection;

  @override
  Future<ComicFollow?> getById(int id) => _collection.getById(id);

  @override
  Future<ComicFollow?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<ComicFollow>> getAll() => _collection.list(includeDeleted: true);

  @override
  Future<List<ComicFollow>> listActive() async {
    final rows = await _collection.list();
    return <ComicFollow>[
      for (final row in rows)
        if (!row.deleted) row,
    ];
  }

  @override
  Future<List<ComicFollow>> listActiveInWorker() => listActive();

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(ComicFollow value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<ComicFollow> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 阅读偏好

class RemoteReadPreferenceRepository implements ComicReadPreferenceRepository {
  RemoteReadPreferenceRepository(this.db) : _collection = _build(db);

  static _Collection<ComicReadPreference> _build(RemoteDatabase db) =>
      _Collection<ComicReadPreference>(
        db,
        route: ServerCollections.readPreferences,
        table: ComicReadPreferenceRepository.table,
        fromJson: ComicReadPreference.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<ComicReadPreference> _collection;

  @override
  Future<ComicReadPreference?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<ComicReadPreference>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<List<ComicReadPreference>> listActive() async {
    final rows = await _collection.list();
    return <ComicReadPreference>[
      for (final row in rows)
        if (!row.deleted) row,
    ];
  }

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(ComicReadPreference value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<ComicReadPreference> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 已读章节

class RemoteReadChapterRepository implements ComicReadChapterRepository {
  RemoteReadChapterRepository(this.db) : _collection = _build(db);

  static _Collection<ComicReadChapter> _build(RemoteDatabase db) =>
      _Collection<ComicReadChapter>(
        db,
        route: ServerCollections.readChapters,
        table: ComicReadChapterRepository.table,
        fromJson: ComicReadChapter.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<ComicReadChapter> _collection;

  @override
  Future<ComicReadChapter?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<ComicReadChapter>> listByComic({
    required String source,
    required String comicId,
  }) async {
    final rows = await getAll();
    return <ComicReadChapter>[
      for (final row in rows)
        if (row.source == source && row.comicId == comicId) row,
    ];
  }

  @override
  Future<List<ComicReadChapter>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(ComicReadChapter value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<ComicReadChapter> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 章节人为已读标记

class RemoteComicChapterReadMarkRepository
    implements ComicChapterReadMarkRepository {
  RemoteComicChapterReadMarkRepository(this.db);

  final RemoteDatabase db;
  final List<ComicChapterReadMark> _rows = <ComicChapterReadMark>[];
  int _nextId = 1;

  @override
  Future<ComicChapterReadMark?> getByKey(String uniqueKey) async {
    for (final row in _rows) {
      if (row.uniqueKey == uniqueKey) return row;
    }
    return null;
  }

  @override
  Future<List<ComicChapterReadMark>> listByComic({
    required String source,
    required String comicId,
  }) async =>
      <ComicChapterReadMark>[
        for (final row in _rows)
          if (row.source == source && row.comicId == comicId) row,
      ]..sort((a, b) {
        final order = a.chapterOrder.compareTo(b.chapterOrder);
        return order != 0 ? order : a.id.compareTo(b.id);
      });

  @override
  Future<List<ComicChapterReadMark>> getAll() async =>
      List<ComicChapterReadMark>.of(_rows);

  @override
  Future<int> count() async => _rows.length;

  @override
  Future<int> put(ComicChapterReadMark value) async {
    final index = _rows.indexWhere(
      (row) =>
          row.uniqueKey == value.uniqueKey ||
          (value.id > 0 && row.id == value.id),
    );
    if (index >= 0) {
      final updated = value.copyWith(
        id: value.id > 0 ? value.id : _rows[index].id,
      );
      _rows[index] = updated;
      return updated.id;
    }
    final id = value.id > 0 ? value.id : _nextId++;
    _rows.add(value.copyWith(id: id));
    if (id >= _nextId) _nextId = id + 1;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicChapterReadMark> values) async {
    final ids = <int>[];
    for (final value in values) {
      ids.add(await put(value));
    }
    return ids;
  }

  @override
  Future<int> removeAll() async {
    final count = _rows.length;
    _rows.clear();
    return count;
  }
}

// ---------------------------------------------------------------- 搜索书签

class RemoteSearchBookmarkRepository implements SearchBookmarkRepository {
  RemoteSearchBookmarkRepository(this.db) : _collection = _build(db);

  static _Collection<SearchBookmark> _build(RemoteDatabase db) =>
      _Collection<SearchBookmark>(
        db,
        route: ServerCollections.searchBookmarks,
        table: SearchBookmarkRepository.table,
        fromJson: SearchBookmark.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<SearchBookmark> _collection;

  @override
  Future<SearchBookmark?> getById(int id) => _collection.getById(id);

  @override
  Future<SearchBookmark?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<SearchBookmark>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(SearchBookmark value) => _collection.put(value);

  @override
  Future<int> removeById(int id) => _collection.removeById(id);

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 搜索订阅

class RemoteSearchSubscriptionRepository
    implements SearchSubscriptionRepository {
  RemoteSearchSubscriptionRepository(this.db) : _collection = _build(db);

  static _Collection<SearchSubscription> _build(RemoteDatabase db) =>
      _Collection<SearchSubscription>(
        db,
        route: ServerCollections.searchSubscriptions,
        table: SearchSubscriptionRepository.table,
        fromJson: SearchSubscription.fromJson,
        toJson: (value) => value.toJson(),
        keyOf: (value) => value.uniqueKey,
      );

  final RemoteDatabase db;
  final _Collection<SearchSubscription> _collection;

  @override
  Future<SearchSubscription?> getById(int id) => _collection.getById(id);

  @override
  Future<SearchSubscription?> getByKey(String uniqueKey) =>
      _collection.getByKey(uniqueKey);

  @override
  Future<List<SearchSubscription>> getAll() =>
      _collection.list(includeDeleted: true);

  @override
  Future<List<SearchSubscription>> listActive() async {
    final rows = await _collection.list();
    // 服务端按 id 返回；这里补齐与 SQLite 侧一致的排序（有更新的在前）。
    return <SearchSubscription>[
      for (final row in rows)
        if (!row.deleted) row,
    ]..sort((a, b) {
      if (a.hasUpdate != b.hasUpdate) return a.hasUpdate ? -1 : 1;
      return b.updateTime.compareTo(a.updateTime);
    });
  }

  @override
  Future<int> count() async => (await getAll()).length;

  @override
  Future<int> put(SearchSubscription value) => _collection.put(value);

  @override
  Future<List<int>> putMany(List<SearchSubscription> values) =>
      _collection.putMany(values);

  @override
  Future<int> removeAll() => _collection.removeAll();
}

// ---------------------------------------------------------------- 下载任务

/// Web 端没有本地下载队列：任务由服务端 worker 串行执行，
/// 队列状态通过 `DownloadServiceManager.serverTaskStream` 推送。
///
/// 这个仓库只保留内存态，避免下载页读取本地队列时崩溃。
class RemoteDownloadTaskRepository implements DownloadTaskRepository {
  RemoteDownloadTaskRepository(this.db);

  final RemoteDatabase db;

  final List<DownloadTask> _tasks = <DownloadTask>[];
  final StreamController<List<DownloadTask>> _changes =
      StreamController<List<DownloadTask>>.broadcast();

  List<DownloadTask> get _completed => <DownloadTask>[
    for (final task in _tasks)
      if (task.isCompleted) task,
  ];

  List<DownloadTask> get _incomplete => <DownloadTask>[
    for (final task in _tasks)
      if (!task.isCompleted) task,
  ];

  void _emit() {
    if (_changes.isClosed) return;
    _changes
      ..add(List<DownloadTask>.of(_completed))
      ..add(List<DownloadTask>.of(_incomplete));
  }

  @override
  Future<DownloadTask?> getById(int id) async {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  @override
  Future<List<DownloadTask>> getAll() async => List<DownloadTask>.of(_tasks);

  @override
  Future<List<DownloadTask>> listIncomplete() async => _incomplete;

  @override
  Future<List<DownloadTask>> listCompleted() async => _completed;

  @override
  Future<List<DownloadTask>> listByComicId(String comicId) async =>
      <DownloadTask>[
        for (final task in _tasks)
          if (task.comicId == comicId) task,
      ];

  @override
  Future<int> count() async => _tasks.length;

  @override
  Future<int> countIncomplete() async => _incomplete.length;

  @override
  Future<int> put(DownloadTask value) async {
    final index = _tasks.indexWhere((task) => task.id == value.id);
    if (index >= 0) {
      _tasks[index] = value;
    } else {
      _tasks.add(value);
    }
    _emit();
    return value.id;
  }

  @override
  Future<List<int>> putMany(List<DownloadTask> values) async => <int>[
    for (final value in values) await put(value),
  ];

  @override
  Future<int> removeById(int id) async {
    final before = _tasks.length;
    _tasks.removeWhere((task) => task.id == id);
    _emit();
    return before - _tasks.length;
  }

  @override
  Future<int> removeByIds(List<int> ids) async {
    var removed = 0;
    for (final id in ids) {
      removed += await removeById(id);
    }
    return removed;
  }

  @override
  Future<int> removeAll() async {
    final removed = _tasks.length;
    _tasks.clear();
    _emit();
    return removed;
  }

  @override
  Future<int> saveDownloadRecordWithRootLink({
    required UnifiedComicDownload record,
    required String linkUniqueKey,
    required String linkComicKey,
    required String deviceId,
  }) {
    throw UnsupportedError('Web 端的下载记录由 breeze-server 负责写入');
  }

  @override
  Future<int> saveDownloadRecordWithLinks({
    required UnifiedComicDownload record,
    required String linkComicKey,
    required List<String?> targetFolderSyncIds,
    required String deviceId,
  }) {
    throw UnsupportedError('Web 端的下载记录由 breeze-server 负责写入');
  }

  @override
  Stream<List<DownloadTask>> watchIncomplete() async* {
    yield _incomplete;
    await for (final tasks in _changes.stream) {
      yield <DownloadTask>[
        for (final task in tasks)
          if (!task.isCompleted) task,
      ];
    }
  }

  @override
  Stream<List<DownloadTask>> watchIncompleteByComicId(String comicId) async* {
    final trimmed = comicId.trim();
    yield <DownloadTask>[
      for (final task in _incomplete)
        if (task.comicId.trim() == trimmed) task,
    ];
    await for (final tasks in _changes.stream) {
      yield <DownloadTask>[
        for (final task in tasks)
          if (!task.isCompleted && task.comicId.trim() == trimmed) task,
      ];
    }
  }

  @override
  Stream<List<DownloadTask>> watchCompleted() async* {
    yield _completed;
    await for (final tasks in _changes.stream) {
      yield <DownloadTask>[
        for (final task in tasks)
          if (task.isCompleted) task,
      ];
    }
  }
}

// ---------------------------------------------------------------- 旧表

/// 旧 Bika / Jm 表只参与原生端迁移与备份；Web 端没有这些数据。
class RemoteLegacyComicRepository implements LegacyComicRepository {
  const RemoteLegacyComicRepository(this.db);

  final RemoteDatabase db;

  @override
  Future<List<BikaComicHistory>> listBikaHistories() async =>
      const <BikaComicHistory>[];

  @override
  Future<List<BikaComicDownload>> listBikaDownloads() async =>
      const <BikaComicDownload>[];

  @override
  Future<List<JmFavorite>> listJmFavorites() async => const <JmFavorite>[];

  @override
  Future<List<JmHistory>> listJmHistories() async => const <JmHistory>[];

  @override
  Future<List<JmDownload>> listJmDownloads() async => const <JmDownload>[];

  @override
  Future<int> clearBikaHistories() async => 0;

  @override
  Future<int> clearBikaDownloads() async => 0;

  @override
  Future<int> clearJmFavorites() async => 0;

  @override
  Future<int> clearJmHistories() async => 0;

  @override
  Future<int> clearJmDownloads() async => 0;

  @override
  Future<int> restoreBikaHistories(List<Map<String, dynamic>> rows) {
    throw UnsupportedError('Web 端不支持恢复旧 Bika 表数据');
  }

  @override
  Future<int> restoreBikaDownloads(List<Map<String, dynamic>> rows) {
    throw UnsupportedError('Web 端不支持恢复旧 Bika 表数据');
  }

  @override
  Future<int> restoreJmFavorites(List<Map<String, dynamic>> rows) {
    throw UnsupportedError('Web 端不支持恢复旧 Jm 表数据');
  }

  @override
  Future<int> restoreJmHistories(List<Map<String, dynamic>> rows) {
    throw UnsupportedError('Web 端不支持恢复旧 Jm 表数据');
  }

  @override
  Future<int> restoreJmDownloads(List<Map<String, dynamic>> rows) {
    throw UnsupportedError('Web 端不支持恢复旧 Jm 表数据');
  }
}
