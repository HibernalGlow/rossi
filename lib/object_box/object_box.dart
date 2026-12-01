import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:zephyr/main.dart';
import 'package:zephyr/util/get_path.dart';

import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/objectbox.g.dart';

/// 数据库 schema 比当前代码新（通常是用户降级安装）。
class ObjectBoxSchemaMismatchException implements Exception {
  const ObjectBoxSchemaMismatchException(this.details);

  final String details;

  @override
  String toString() => 'ObjectBoxSchemaMismatchException: $details';
}

class ObjectBox {
  late final Store store;

  static Future<ObjectBox>? _initFuture; // 用于内存锁定的 Future

  late final Box<BikaComicHistory> _bikaComicHistoryBox;
  late final Box<BikaComicDownload> _bikaComicDownloadBox;

  late final Box<JmFavorite> _jmFavoriteBox;
  late final Box<JmHistory> _jmHistoryBox;
  late final Box<JmDownload> _jmDownloadBox;
  late final Box<UnifiedComicFavorite> _unifiedComicFavoriteBox;
  late final Box<UnifiedComicHistory> _unifiedComicHistoryBox;
  late final Box<UnifiedComicDownload> _unifiedComicDownloadBox;

  late final Box<UserSetting> _userSettingBox;

  late final Box<DownloadTask> _downloadTaskBox;

  late final Box<PluginConfig> _pluginConfigBox;
  late final Box<PluginInfo> _pluginInfoBox;

  late final Box<ComicFolder> _comicFolderBox;
  late final Box<ComicLink> _comicLinkBox;
  late final Box<ComicFollow> _comicFollowBox;
  late final Box<ComicReadPreference> _comicReadPreferenceBox;
  late final Box<ComicReadChapter> _comicReadChapterBox;
  late final Box<ComicChapterReadMark> _comicChapterReadMarkBox;
  late final Box<SearchBookmark> _searchBookmarkBox;

  void close() {
    store.close();
  }

  /// 用已有的 [Store] 构造包装器（例如 `Store.runAsync` 回调里传入的 store）。
  /// 不接管 store 生命周期，调用方负责关闭。
  factory ObjectBox.fromStore(Store store) => ObjectBox._create(store);

  ObjectBox._create(this.store) {
    _bikaComicHistoryBox = store.box<BikaComicHistory>();
    _bikaComicDownloadBox = store.box<BikaComicDownload>();

    _jmFavoriteBox = store.box<JmFavorite>();
    _jmHistoryBox = store.box<JmHistory>();
    _jmDownloadBox = store.box<JmDownload>();
    _unifiedComicFavoriteBox = store.box<UnifiedComicFavorite>();
    _unifiedComicHistoryBox = store.box<UnifiedComicHistory>();
    _unifiedComicDownloadBox = store.box<UnifiedComicDownload>();

    _userSettingBox = store.box<UserSetting>();

    _downloadTaskBox = store.box<DownloadTask>();

    _pluginConfigBox = store.box<PluginConfig>();
    _pluginInfoBox = store.box<PluginInfo>();

    _comicFolderBox = store.box<ComicFolder>();
    _comicLinkBox = store.box<ComicLink>();
    _comicFollowBox = store.box<ComicFollow>();
    _comicReadPreferenceBox = store.box<ComicReadPreference>();
    _comicReadChapterBox = store.box<ComicReadChapter>();
    _comicChapterReadMarkBox = store.box<ComicChapterReadMark>();
    _searchBookmarkBox = store.box<SearchBookmark>();
  }

  static Future<ObjectBox> create({String? dbRootPath}) async {
    // 同 Isolate 保护：如果已经有初始化任务在跑，直接返回同一个 Future
    if (_initFuture != null) return _initFuture!;

    _initFuture = _doInit(dbRootPath: dbRootPath);
    return _initFuture!;
  }

  /// 测试专用：重置初始化 Future，使下一次 [create] 能使用新的 [dbRootPath]。
  /// 调用方应自行关闭旧 Store 并清理目录。
  static void resetForTests() {
    _initFuture = null;
  }

  static Future<ObjectBox> _doInit({String? dbRootPath}) async {
    final dbPath = p.join(dbRootPath ?? await getDbPath(), "breeze_db");

    // 尝试次数限制，防止死循环
    int retryCount = 0;
    while (retryCount < 3) {
      try {
        // 1. 尝试直接 Attach (这是最快且最轻量的)
        final store = Store.attach(getObjectBoxModel(), dbPath);
        return ObjectBox._create(store);
      } catch (e) {
        logger.e(e);
        // 2. 如果 Attach 失败，尝试 Open
        try {
          final store = await openStore(directory: dbPath);
          return ObjectBox._create(store);
        } catch (innerError) {
          final message = innerError.toString();
          // 用户降级安装时，数据库 entity ID 会比当前代码新，无法打开。
          if (message.contains('higher than') &&
              message.contains('from model')) {
            throw ObjectBoxSchemaMismatchException(message);
          }
          // 3. 并发核心处理：如果是由于锁冲突导致的 10199 错误
          if (message.contains('10199') ||
              message.contains('Input/output error')) {
            retryCount++;
            // 稍微等一下（给另一个线程一点时间完成 Open）
            await Future.delayed(Duration(milliseconds: 200 * retryCount));
            // 进入下一轮 while 循环再次尝试 attach
            continue;
          }
          // 其他严重错误（如路径不可写、磁盘已满）直接抛出
          rethrow;
        }
      }
    }
    throw Exception("ObjectBox 初始化失败：在多次尝试后仍无法获取数据库锁。");
  }

  Box<BikaComicHistory> get bikaHistoryBox => _bikaComicHistoryBox;

  Box<BikaComicDownload> get bikaDownloadBox => _bikaComicDownloadBox;

  Box<JmFavorite> get jmFavoriteBox => _jmFavoriteBox;

  Box<JmHistory> get jmHistoryBox => _jmHistoryBox;

  Box<JmDownload> get jmDownloadBox => _jmDownloadBox;

  Box<UnifiedComicFavorite> get unifiedFavoriteBox => _unifiedComicFavoriteBox;

  Box<UnifiedComicHistory> get unifiedHistoryBox => _unifiedComicHistoryBox;

  Box<UnifiedComicDownload> get unifiedDownloadBox => _unifiedComicDownloadBox;

  Box<UserSetting> get userSettingBox => _userSettingBox;

  Box<DownloadTask> get downloadTaskBox => _downloadTaskBox;

  Box<PluginConfig> get pluginConfigBox => _pluginConfigBox;

  Box<PluginInfo> get pluginInfoBox => _pluginInfoBox;

  Box<ComicFolder> get comicFolderBox => _comicFolderBox;

  Box<ComicLink> get comicLinkBox => _comicLinkBox;

  Box<ComicFollow> get comicFollowBox => _comicFollowBox;

  Box<ComicReadPreference> get comicReadPreferenceBox =>
      _comicReadPreferenceBox;

  Box<ComicReadChapter> get comicReadChapterBox => _comicReadChapterBox;
  Box<ComicChapterReadMark> get comicChapterReadMarkBox =>
      _comicChapterReadMarkBox;

  Box<SearchBookmark> get searchBookmarkBox => _searchBookmarkBox;

  /// 在当前 isolate 中以只读事务收集所有 ObjectBox 数据并序列化为 JSON。
  ///
  /// 调用方应确保当前 isolate 是后台 isolate，避免阻塞 UI。
  String collectAllDataJson({bool removeIds = false}) {
    return store.runInTransaction<String>(
      TxMode.read,
      () => _collectObjectBoxDataJson(store, removeIds),
    );
  }

  /// 在 ObjectBox worker isolate 中以只读事务收集所有数据并序列化为 JSON。
  ///
  /// 适用于当前运行在 UI isolate 的调用方，例如手动数据备份。
  /// [removeIds] 仅供可恢复的数据备份使用；启动快照默认保留所有字段。
  Future<String> collectAllDataJsonAsync({bool removeIds = false}) {
    return store.runInTransactionAsync<String, bool>(
      TxMode.read,
      _collectObjectBoxDataJson,
      removeIds,
    );
  }

  void dumpAllData() {
    logger.d("========= ObjectBox Data Dump Start =========");

    _dumpBoxData<BikaComicHistory>(_bikaComicHistoryBox, "BikaComicHistory");
    _dumpBoxData<BikaComicDownload>(_bikaComicDownloadBox, "BikaComicDownload");

    _dumpBoxData<JmFavorite>(_jmFavoriteBox, "JmFavorite");
    _dumpBoxData<JmHistory>(_jmHistoryBox, "JmHistory");
    _dumpBoxData<JmDownload>(_jmDownloadBox, "JmDownload");

    _dumpBoxData<UnifiedComicFavorite>(
      _unifiedComicFavoriteBox,
      "UnifiedComicFavorite",
    );
    _dumpBoxData<UnifiedComicHistory>(
      _unifiedComicHistoryBox,
      "UnifiedComicHistory",
    );
    _dumpBoxData<UnifiedComicDownload>(
      _unifiedComicDownloadBox,
      "UnifiedComicDownload",
    );

    _dumpBoxData<UserSetting>(_userSettingBox, "UserSetting");
    _dumpBoxData<DownloadTask>(_downloadTaskBox, "DownloadTask");
    _dumpBoxData<PluginConfig>(_pluginConfigBox, "PluginConfig");
    _dumpBoxData<PluginInfo>(_pluginInfoBox, "PluginInfo");
    _dumpBoxData<ComicFolder>(_comicFolderBox, "ComicFolder");
    _dumpBoxData<ComicLink>(_comicLinkBox, "ComicLink");
    _dumpBoxData<ComicFollow>(_comicFollowBox, "ComicFollow");
    _dumpBoxData<ComicReadPreference>(
      _comicReadPreferenceBox,
      "ComicReadPreference",
    );
    _dumpBoxData<ComicReadChapter>(_comicReadChapterBox, "ComicReadChapter");
    _dumpBoxData<SearchBookmark>(_searchBookmarkBox, "SearchBookmark");

    logger.d("=========  ObjectBox Data Dump End  =========");
  }

  /// 私有辅助方法，用于统一格式化输出
  void _dumpBoxData<T>(Box<T> box, String entityName) {
    final data = box.getAll();
    logger.d("[$entityName] 共有 ${data.length} 条记录");
    // for (var item in data) {
    //   logger.d("  -> $item");
    // }
  }
}

/// 该函数会被 ObjectBox 在 worker isolate 中调用，必须保持为顶层函数。
String _collectObjectBoxDataJson(Store store, bool removeIds) {
  List<Map<String, dynamic>> readBox<T>(
    Box<T> box,
    Map<String, dynamic> Function(T item) toJson,
  ) {
    return box.getAll().map((item) {
      final json = toJson(item);
      if (!removeIds) return json;
      return <String, dynamic>{...json}..remove('id');
    }).toList();
  }

  final data = <String, dynamic>{
    'bikaComicHistory': readBox(
      store.box<BikaComicHistory>(),
      (item) => item.toJson(),
    ),
    'bikaComicDownload': readBox(
      store.box<BikaComicDownload>(),
      (item) => item.toJson(),
    ),
    'jmFavorite': readBox(store.box<JmFavorite>(), (item) => item.toJson()),
    'jmHistory': readBox(store.box<JmHistory>(), (item) => item.toJson()),
    'jmDownload': readBox(store.box<JmDownload>(), (item) => item.toJson()),
    'unifiedComicFavorite': readBox(
      store.box<UnifiedComicFavorite>(),
      (item) => item.toJson(),
    ),
    'unifiedComicHistory': readBox(
      store.box<UnifiedComicHistory>(),
      (item) => item.toJson(),
    ),
    'comicFollow': readBox(store.box<ComicFollow>(), (item) => item.toJson()),
    'unifiedComicDownload': readBox(
      store.box<UnifiedComicDownload>(),
      (item) => item.toJson(),
    ),
    'userSetting': readBox(store.box<UserSetting>(), (item) => item.toJson()),
    'downloadTask': readBox(store.box<DownloadTask>(), (item) => item.toJson()),
    'pluginConfig': readBox(store.box<PluginConfig>(), (item) => item.toJson()),
    'pluginInfo': readBox(store.box<PluginInfo>(), (item) => item.toJson()),
    'comicFolder': readBox(store.box<ComicFolder>(), (item) => item.toJson()),
    'comicLink': readBox(store.box<ComicLink>(), (item) => item.toJson()),
    'comicReadPreference': readBox(
      store.box<ComicReadPreference>(),
      (item) => item.toJson(),
    ),
    'comicChapterReadMark': readBox(
      store.box<ComicChapterReadMark>(),
      (item) => item.toJson(),
    ),
    'comicReadChapter': readBox(
      store.box<ComicReadChapter>(),
      (item) => item.toJson(),
    ),
    'searchBookmark': readBox(
      store.box<SearchBookmark>(),
      (item) => item.toJson(),
    ),
  };

  return jsonEncode(data);
}

bool _hasAttachedWorkerStore = false;

/// 在后台 isolate 内通过 [storeRef] 附着同一个原生 [Store] 执行 [fn]。
///
/// 期间同步写入 `objectbox` 供依赖全局引用的服务/查询使用；退出时仅释放
/// Dart 侧引用包装（`Store.fromReference` 的 `_closesNativeStore` 为 false），
/// 不会关闭主 isolate 的原生数据库。嵌套调用时复用外层已附着的实例。
Future<R> withAttachedObjectBox<R>(
  ByteData storeRef,
  FutureOr<R> Function(ObjectBox box) fn,
) async {
  if (_hasAttachedWorkerStore) {
    return await fn(objectbox);
  }
  final store = Store.fromReference(getObjectBoxModel(), storeRef);
  final box = ObjectBox.fromStore(store);
  objectbox = box;
  _hasAttachedWorkerStore = true;
  try {
    return await fn(box);
  } finally {
    _hasAttachedWorkerStore = false;
    store.close();
  }
}
