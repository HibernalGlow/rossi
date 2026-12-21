/// 下载后端路由与统一入口。
///
/// 上层（详情页 / 阅读器 / 删除 / 导出 / 图片缓存）只依赖这里：
///
/// - **新下载**按 `globalSetting.downloadTargetMode` 路由到本地或服务端；
/// - **读取 / 章节查找 / 已下载集合**始终「本地优先，服务端兜底」；
/// - **删除**本地有记录就删本地，否则删服务端（两边都有时两边都删）。
///
/// 服务端未配置时所有方法退化为纯本地行为，保证不配置服务器时与 Phase 1
/// 完全一致。
///
/// 完整 C/S 模式（Web，或原生切到 [AppClientMode.server]）下没有第二选择：
/// [mode] 恒为 [DownloadTargetMode.server]，地址取设备本地的运行模式配置，
/// 与设置里那份「下载目标」不冲突（UI 会同步隐藏该选项）。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 远端下载相关分支暂作保留。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/network/server/server_http_client.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/download/download_backend.dart';
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_delete_service.dart'
    show DeleteDownloadedChapterResult;
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';
import 'package:zephyr/service/lifecycle/ios_background_keep_alive_service.dart';
import 'package:zephyr/service/lifecycle/ohos_background_task_service.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// 选了「下载到服务器」但没配置服务器地址时抛出。
class DownloadTargetUnavailable implements Exception {
  const DownloadTargetUnavailable();

  @override
  String toString() => t.settings.downloadTargetNeedServer;
}

/// 双下载模式的统一入口。
class DownloadServiceManager {
  DownloadServiceManager({
    GlobalSettingState Function()? readSetting,
    BreezeServerClient Function(String baseUrl)? clientFactory,
    BreezeServerWsClient Function(String baseUrl)? wsFactory,
  }) : _readSetting = readSetting ?? (() => globalSetting),
       _clientFactory = clientFactory ?? _defaultClient,
       _wsFactory = wsFactory ?? _defaultWs;

  /// 全局单例；测试可以整体替换。
  static DownloadServiceManager instance = DownloadServiceManager();

  /// 原生用 `WindHttp` 适配器承载：连接远端服务端时沿用本机代理 / DoH /
  /// 关闭 TLS 校验这些设置（`https` + 自签证书的服务端也能连）；Web 上是标准
  /// `http.Client()`。
  static BreezeServerClient _defaultClient(String baseUrl) =>
      BreezeServerClient(
        baseUrl: baseUrl,
        httpClient: createServerHttpClient(baseUrl: baseUrl),
        ownsHttpClient: true,
      );

  static BreezeServerWsClient _defaultWs(String baseUrl) =>
      BreezeServerWsClient(baseUrl: baseUrl);

  final GlobalSettingState Function() _readSetting;
  final BreezeServerClient Function(String baseUrl) _clientFactory;
  final BreezeServerWsClient Function(String baseUrl) _wsFactory;

  static const LocalDownloadBackend _local = LocalDownloadBackend();

  RemoteDownloadBackend? _remote;
  String _remoteUrl = '';

  GlobalSettingState get _setting => _readSetting();

  LocalDownloadBackend get local => _local;

  /// 当前生效的下载目标。
  ///
  /// 完整 C/S 模式下恒为 [DownloadTargetMode.server]。
  DownloadTargetMode get mode => AppClientModeStore.isServerMode
      ? DownloadTargetMode.server
      : _setting.downloadTargetMode;

  /// 是否配置了服务端地址。
  bool get hasServer => serverUrl.isNotEmpty;

  /// 生效的服务端地址：设备本地运行模式配置优先，其次设置页里的历史值。
  String get serverUrl {
    final fromMode = AppClientModeStore.serverUrl;
    if (fromMode.isNotEmpty) return fromMode;
    return normalizeServerUrl(_setting.serverUrl);
  }

  /// 服务端后端；未配置地址时返回 null。
  RemoteDownloadBackend? get remote {
    final url = serverUrl;
    if (url.isEmpty) {
      _disposeRemote();
      return null;
    }
    if (_remote != null && _remoteUrl == url) return _remote;
    _disposeRemote();
    _remoteUrl = url;
    final client = _clientFactory(url);
    final ws = _wsFactory(url);
    ws.start();
    _remote = RemoteDownloadBackend(client: client, ws: ws);
    return _remote;
  }

  /// 新下载应该走的后端。
  ///
  /// 选了服务器但没配地址时抛 [DownloadTargetUnavailable]，让上层给出明确提示，
  /// 而不是悄悄下到本地或直接失败。
  DownloadBackend get writeBackend {
    if (mode != DownloadTargetMode.server) return _local;
    final backend = remote;
    if (backend == null) throw const DownloadTargetUnavailable();
    return backend;
  }

  /// 服务端任务流（已映射成 `DownloadTask`）；未配置服务端时为 null。
  Stream<List<DownloadTask>>? get serverTaskStream => remote?.taskStream;

  /// 合成 id → 服务端 taskKey。
  String? serverTaskKeyOfId(int id) => _remote?.taskKeyOfId(id);

  // ---------------- 提交下载 ----------------

  /// 按当前模式提交一批章节下载任务。
  Future<void> startDownloadTasks(List<DownloadTaskJson> tasks) async {
    if (tasks.isEmpty) return;
    final backend = writeBackend;
    await backend.enqueueAll(tasks);
  }

  /// 按当前模式提交单个章节下载任务。
  Future<void> startDownloadTask(DownloadTaskJson task) {
    return startDownloadTasks(<DownloadTaskJson>[task]);
  }

  /// 取消某章的下载（两种模式都支持）。
  ///
  /// 注意：本地取消必须直接查询下载任务表，不能以 `_local.hasComic`（已落库的
  /// `UnifiedComicDownload`）作为前置条件——否则首章尚未下完的漫画无法取消。
  Future<void> cancelChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) async {
    await _local.cancelChapter(
      from: from,
      comicId: comicId,
      chapterKey: chapterKey,
    );
    await _remote?.cancelChapter(
      from: from,
      comicId: comicId,
      chapterKey: chapterKey,
    );
  }

  /// 批量取消同一本漫画下的多个章节下载任务。
  Future<int> cancelChapters({
    required String from,
    required String comicId,
    required Iterable<String> chapterKeys,
  }) async {
    final keys = chapterKeys
        .map((key) => key.trim())
        .where((key) => key.isNotEmpty)
        .toList();
    if (keys.isEmpty) return 0;
    final cancelled = await DownloadQueueManager.instance.cancelChapterTasks(
      from: from,
      comicId: comicId,
      chapterKeys: keys,
    );
    if (_remote != null) {
      await _remote!.cancelChapter(
        from: from,
        comicId: comicId,
        chapterKey: keys.first,
      );
    }
    return cancelled;
  }

  /// 取消某本漫画的全部未完成下载任务（本地 + 服务端）。
  Future<int> cancelComicDownloads({
    required String from,
    required String comicId,
  }) async {
    final cancelled = await DownloadQueueManager.instance.cancelComicTasks(
      from: from,
      comicId: comicId,
    );
    await _remote?.cancelChapter(from: from, comicId: comicId, chapterKey: '');
    return cancelled;
  }

  // ---------------- 读取 ----------------

  /// 已下载章节 id：本地 ∪ 服务端。
  Future<Set<String>> downloadedChapterIds({
    required String from,
    required String comicId,
  }) async {
    final ids = <String>{};
    try {
      ids.addAll(
        await _local.downloadedChapterIds(from: from, comicId: comicId),
      );
    } catch (e, s) {
      logger.e(e, stackTrace: s);
    }
    final remoteBackend = remote;
    if (remoteBackend != null) {
      try {
        ids.addAll(
          await remoteBackend.downloadedChapterIds(
            from: from,
            comicId: comicId,
          ),
        );
      } catch (e, s) {
        logger.w('读取服务端已下载章节失败', error: e, stackTrace: s);
      }
    }
    return ids;
  }

  /// 已下载章节 id 变化流：本地表变更与服务端 WebSocket 事件都会触发。
  Stream<Set<String>> watchDownloadedChapterIds({
    required String from,
    required String comicId,
  }) {
    final remoteBackend = remote;
    if (remoteBackend == null) {
      return _local.watchDownloadedChapterIds(from: from, comicId: comicId);
    }
    final controller = StreamController<Set<String>>();
    final subscriptions = <StreamSubscription<Set<String>>>[];
    var localIds = const <String>{};
    var remoteIds = const <String>{};
    var closed = false;

    void emit() {
      if (closed) return;
      controller.add(<String>{...localIds, ...remoteIds});
    }

    controller.onListen = () {
      subscriptions
        ..add(
          _local.watchDownloadedChapterIds(from: from, comicId: comicId).listen(
            (ids) {
              localIds = ids;
              emit();
            },
          ),
        )
        ..add(
          remoteBackend
              .watchDownloadedChapterIds(from: from, comicId: comicId)
              .listen((ids) {
                remoteIds = ids;
                emit();
              }),
        );
    };
    controller.onCancel = () async {
      closed = true;
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };
    return controller.stream;
  }

  /// 章节查找：本地优先，未命中再查服务端。
  Future<DownloadChapterLookup> lookupDownloadedChapter({
    required String from,
    required String comicId,
    List<String> chapterKeys = const <String>[],
    int? order,
    bool fallbackFirst = false,
    bool includeRecord = false,
  }) async {
    DownloadChapterLookup localLookup = const DownloadChapterLookup(
      chapter: null,
      chapterCount: 0,
      record: null,
    );
    try {
      localLookup = await _local.lookupDownloadedChapter(
        from: from,
        comicId: comicId,
        chapterKeys: chapterKeys,
        order: order,
        fallbackFirst: fallbackFirst,
        includeRecord: includeRecord,
      );
    } catch (e, s) {
      logger.w('本地章节查找失败', error: e, stackTrace: s);
    }
    if (localLookup.chapter != null &&
        (!includeRecord || localLookup.record != null)) {
      return localLookup;
    }
    final remoteBackend = remote;
    if (remoteBackend == null) return localLookup;
    try {
      final remoteLookup = await remoteBackend.lookupDownloadedChapter(
        from: from,
        comicId: comicId,
        chapterKeys: chapterKeys,
        order: order,
        fallbackFirst: fallbackFirst,
        includeRecord: includeRecord,
      );
      if (remoteLookup.chapter == null) return localLookup;
      return remoteLookup;
    } catch (e, s) {
      logger.w('服务端章节查找失败', error: e, stackTrace: s);
      return localLookup;
    }
  }

  /// 读取已下载章节的图片列表：本地优先，本地没有时读服务端。
  ///
  /// [order] 是章节序号，服务端按 order 定位章节，因此阅读入口只传 order 也能用。
  Future<NormalComicEpInfo> readLocalChapter({
    required String pluginId,
    required String comicId,
    required int epsId,
    String chapterKey = '',
  }) async {
    Object? localError;
    StackTrace? localStack;
    try {
      final task = LocalChapterReadTask(
        pluginId: pluginId,
        comicId: comicId,
        epsId: epsId,
      );
      final info = await database.runInIsolateWithDb(
        (db) => readLocalChapterInIsolate(db, task),
      );
      if (info.docs.isNotEmpty) return info;
    } catch (error, stackTrace) {
      localError = error;
      localStack = stackTrace;
    }

    final remoteBackend = remote;
    if (remoteBackend != null) {
      try {
        final info = await remoteBackend.readChapterPages(
          from: pluginId,
          comicId: comicId,
          order: epsId,
          chapterKey: chapterKey,
        );
        if (info != null && info.docs.isNotEmpty) return info;
      } catch (error, stackTrace) {
        logger.w('读取服务端章节失败', error: error, stackTrace: stackTrace);
      }
    }

    if (localError != null) {
      Error.throwWithStackTrace(localError, localStack ?? StackTrace.current);
    }
    throw StateError('本地下载没有章节数据: $pluginId:$comicId');
  }

  /// 服务端是否存有这本漫画。
  Future<bool> isServerComic({
    required String from,
    required String comicId,
  }) async {
    final remoteBackend = remote;
    if (remoteBackend == null) return false;
    try {
      return await remoteBackend.hasComic(from: from, comicId: comicId);
    } catch (e, s) {
      logger.w('查询服务端下载记录失败', error: e, stackTrace: s);
      return false;
    }
  }

  /// 本机是否存有这本漫画的下载记录。
  Future<bool> isLocalComic({required String from, required String comicId}) {
    return _local.hasComic(from: from, comicId: comicId);
  }

  // ---------------- 删除 ----------------

  /// 删除单章：本地有记录删本地，否则删服务端。
  Future<DeleteDownloadedChapterResult> deleteDownloadedChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) async {
    if (await _local.hasComic(from: from, comicId: comicId)) {
      return _local.deleteDownloadedChapter(
        from: from,
        comicId: comicId,
        chapterKey: chapterKey,
      );
    }
    final remoteBackend = remote;
    if (remoteBackend == null) return DeleteDownloadedChapterResult.notFound;
    return remoteBackend.deleteDownloadedChapter(
      from: from,
      comicId: comicId,
      chapterKey: chapterKey,
    );
  }

  /// 删除整本：本地与服务端都删（各自幂等）。
  Future<void> deleteWholeComicDownload({
    required String from,
    required String comicId,
  }) async {
    try {
      await _local.deleteWholeComicDownload(from: from, comicId: comicId);
    } catch (e, s) {
      logger.w('删除本地下载失败', error: e, stackTrace: s);
    }
    final remoteBackend = remote;
    if (remoteBackend == null) return;
    try {
      await remoteBackend.deleteWholeComicDownload(
        from: from,
        comicId: comicId,
      );
    } catch (e, s) {
      logger.w('删除服务端下载失败', error: e, stackTrace: s);
    }
  }

  /// 取消某本漫画在服务端的排队 / 运行中任务。
  Future<void> cancelServerTasks({
    required String from,
    required String comicId,
  }) async {
    final remoteBackend = remote;
    if (remoteBackend == null) return;
    await remoteBackend.cancelChapter(
      from: from,
      comicId: comicId,
      chapterKey: '',
    );
  }

  // ---------------- 服务端图片资产 ----------------

  /// 从服务端取一张已下载图片的字节。
  ///
  /// 返回 null 表示服务端没有这张图（或没配置服务器），调用方继续走在线插件。
  Future<Uint8List?> fetchServerAsset({
    required String source,
    required String comicId,
    required String path,
    String chapterId = '',
    String storageChapterId = '',
    String etag = '',
  }) async {
    final remoteBackend = remote;
    if (remoteBackend == null) return null;
    try {
      return await remoteBackend.fetchAssetBytes(
        source: source,
        comicId: comicId,
        path: path,
        chapterKey: chapterId,
        storageChapterKey: storageChapterId,
        etag: etag,
      );
    } catch (e, s) {
      logger.w('从服务端读取图片失败: $source:$comicId $path', error: e, stackTrace: s);
      return null;
    }
  }

  /// 服务端客户端；导出等需要直接流式下载的场景使用。
  BreezeServerClient? get serverClient => remote?.client;

  /// 拉取服务端任务列表（下载页首次展示 / WS 补齐）。
  Future<List<DownloadTask>> refreshServerTasks() async {
    final remoteBackend = remote;
    if (remoteBackend == null) return const <DownloadTask>[];
    return remoteBackend.refreshTasks();
  }

  /// 按任务 id 取消：负数 id 是服务端合成任务，其余走本地队列按指定 ID 取消。
  Future<void> cancelTaskById(int taskId) async {
    if (taskId < 0) {
      final key = serverTaskKeyOfId(taskId);
      if (key != null) await cancelServerTaskByKey(key);
      return;
    }
    await DownloadQueueManager.instance.cancelTasksByIds(<int>[taskId]);
  }

  /// 按任务 id 列表批量取消（自动区分本地任务与服务端合成任务）。
  Future<int> cancelTasksByIds(Iterable<int> taskIds) async {
    final localIds = <int>[];
    final serverKeys = <String>{};
    for (final id in taskIds) {
      if (id < 0) {
        final key = serverTaskKeyOfId(id);
        if (key != null && key.isNotEmpty) serverKeys.add(key);
      } else if (id > 0) {
        localIds.add(id);
      }
    }
    var count = 0;
    if (localIds.isNotEmpty) {
      count += await DownloadQueueManager.instance.cancelTasksByIds(localIds);
    }
    for (final key in serverKeys) {
      await cancelServerTaskByKey(key);
      count += 1;
    }
    return count;
  }

  /// 取消所有未完成下载任务（本地全部队列 + 服务端活跃任务）。
  Future<int> cancelAllTasks() async {
    var count = await DownloadQueueManager.instance.cancelAllTasks();
    final remoteBackend = _remote;
    if (remoteBackend != null) {
      count += await remoteBackend.cancelAllActiveTasks();
    }
    return count;
  }

  /// 按任务 id 重试：负数 id 是服务端合成任务，其余走本地队列。
  Future<void> retryTaskById(int taskId) async {
    if (taskId < 0) {
      final key = serverTaskKeyOfId(taskId);
      if (key != null) await retryServerTaskByKey(key);
      return;
    }
    await DownloadQueueManager.instance.retryTask(taskId);
  }

  /// 按任务 id 从队列移除：负数 id 是服务端合成任务，其余删本地记录。
  Future<void> deleteTaskById(int taskId) async {
    if (taskId < 0) {
      final key = serverTaskKeyOfId(taskId);
      if (key != null) await removeServerTaskByKey(key);
      return;
    }
    await database.downloadTasks.removeById(taskId);
  }

  /// 取消 / 重试 / 移除服务端任务。
  Future<void> cancelServerTaskByKey(String taskKey) async {
    await _remote?.cancelTaskByKey(taskKey);
  }

  Future<void> retryServerTaskByKey(String taskKey) async {
    await _remote?.retryTaskByKey(taskKey);
  }

  Future<void> removeServerTaskByKey(String taskKey) async {
    await _remote?.removeTaskByKey(taskKey);
  }

  /// 释放缓存的服务端连接（关闭时会重连，切换服务器地址也会重建）。
  void dispose() {
    _disposeRemote();
  }

  void _disposeRemote() {
    final backend = _remote;
    if (backend == null) return;
    _remote = null;
    _remoteUrl = '';
    unawaited(backend.dispose());
  }
}

/// 启动一个单章节下载任务。
///
/// 路由到当前下载模式对应的后端；Android 上只在本地下载时提权前台服务，
/// 服务端下载不需要应用保活。
Future<void> startDownloadTask(DownloadTaskJson task) async {
  logger.d(
    'startDownloadTask: comicId=${task.comicId}, chapter=${task.chapterKey}',
  );
  await DownloadServiceManager.instance.startDownloadTask(task);
  await _ensureForegroundService(<DownloadTaskJson>[task]);
}

/// 批量启动单章节下载任务（多选下载）。
Future<void> startDownloadTasks(List<DownloadTaskJson> tasks) async {
  for (final task in tasks) {
    logger.d(
      'startDownloadTasks: comicId=${task.comicId}, chapter=${task.chapterKey}',
    );
  }
  await DownloadServiceManager.instance.startDownloadTasks(tasks);
  await _ensureForegroundService(tasks);
}

Future<void> _ensureForegroundService(List<DownloadTaskJson> tasks) async {
  if (tasks.isEmpty) return;
  if (!BreezePlatform.isAndroid &&
      !BreezePlatform.isOhos &&
      !BreezePlatform.isIOS) {
    return;
  }
  if (DownloadServiceManager.instance.mode != DownloadTargetMode.local) return;
  if (BreezePlatform.isIOS) {
    await IosBackgroundKeepAliveService.instance.start();
    return;
  }
  if (BreezePlatform.isOhos) {
    await OhosBackgroundTaskService.instance.start();
    return;
  }
  await ForegroundTaskService.instance.start();
}
