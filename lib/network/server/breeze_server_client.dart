/// `breeze-server` 的 HTTP 客户端。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 只依赖 `package:http`，不引入 `dart:io`，因此 Phase 4 的 Web（WASM）
/// 客户端可以直接复用同一个实现。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:zephyr/network/server/breeze_server_plugins.dart';
import 'package:zephyr/network/server/server_endpoint.dart';

export 'package:zephyr/network/server/breeze_server_plugins.dart'
    show
        ServerCacheClearResult,
        ServerCloudPluginList,
        ServerCollections,
        ServerPluginCallResult,
        ServerPluginFetchResult,
        ServerPluginInfo,
        ServerPluginUpdateCheck,
        ServerStorageStats;

/// 服务端返回的统一错误结构：`{"error": {"code": 404, "message": "..."}}`。
class BreezeServerException implements Exception {
  const BreezeServerException(
    this.message, {
    this.statusCode,
    this.code,
    this.reason,
  });

  final String message;
  final int? statusCode;
  final int? code;

  /// 服务端 `error.reason`：需要分支处理的场景（云同步等）才有值。
  final String? reason;

  /// 资源不存在（服务端 404），调用方可以据此走本地兜底。
  bool get isNotFound => statusCode == 404 || code == 404;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' [$statusCode]';
    return 'breeze-server$status: $message';
  }
}

/// `GET /api/v1/health`
class BreezeServerHealth {
  const BreezeServerHealth({
    required this.status,
    required this.version,
    required this.schemaVersion,
    required this.uptimeSecs,
    required this.dataDir,
    required this.downloadsRoot,
  });

  final String status;
  final String version;
  final int schemaVersion;
  final int uptimeSecs;
  final String dataDir;
  final String downloadsRoot;

  bool get isOk => status == 'ok';

  factory BreezeServerHealth.fromJson(Map<String, dynamic> json) {
    return BreezeServerHealth(
      status: _string(json['status']),
      version: _string(json['version']),
      schemaVersion: _int(json['schemaVersion']),
      uptimeSecs: _int(json['uptimeSecs']),
      dataDir: _string(json['dataDir']),
      downloadsRoot: _string(json['downloadsRoot']),
    );
  }
}

/// 服务端运行时网络配置（`GET|PUT /api/v1/runtime/network`）。
///
/// 这些开关直接作用于 `breeze-server` 的出站 HTTP 客户端：插件请求、图片代理
/// 与下载都按它生效。配置持久化在服务端 SQLite（`app_meta`）里，重启保留。
class ServerRuntimeNetwork {
  const ServerRuntimeNetwork({
    this.proxy = '',
    this.socks5Proxy = '',
    this.dohEnabled = false,
    this.dohProviders = const <String>[],
    this.tlsVerify = false,
    this.allowPrivateNetwork = true,
    this.requestsBlocked = false,
  });

  /// HTTP 代理，例如 `http://127.0.0.1:7890`；空表示不使用。
  final String proxy;

  /// SOCKS5 代理；非空时优先于 [proxy]。
  final String socks5Proxy;

  final bool dohEnabled;
  final List<String> dohProviders;

  /// 是否校验 TLS 证书（默认关闭，与服务端 `tlsVerify` 语义一致）。
  final bool tlsVerify;

  /// 是否放行内网 / 保留地址段。
  final bool allowPrivateNetwork;

  /// 是否阻断所有插件 HTTP 请求（离线调试）。
  final bool requestsBlocked;

  factory ServerRuntimeNetwork.fromJson(Map<String, dynamic> json) {
    final providers = json['dohProviders'];
    return ServerRuntimeNetwork(
      proxy: _string(json['proxy']),
      socks5Proxy: _string(json['socks5Proxy']),
      dohEnabled: _bool(json['dohEnabled']),
      dohProviders: providers is List
          ? <String>[
              for (final item in providers)
                if (_string(item).isNotEmpty) _string(item),
            ]
          : const <String>[],
      tlsVerify: _bool(json['tlsVerify']),
      allowPrivateNetwork:
          json['allowPrivateNetwork'] == null ||
          _bool(json['allowPrivateNetwork']),
      requestsBlocked: _bool(json['requestsBlocked']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'proxy': proxy,
    'socks5Proxy': socks5Proxy,
    'dohEnabled': dohEnabled,
    'dohProviders': dohProviders,
    'tlsVerify': tlsVerify,
    'allowPrivateNetwork': allowPrivateNetwork,
    'requestsBlocked': requestsBlocked,
  };

  ServerRuntimeNetwork copyWith({
    String? proxy,
    String? socks5Proxy,
    bool? dohEnabled,
    List<String>? dohProviders,
    bool? tlsVerify,
    bool? allowPrivateNetwork,
    bool? requestsBlocked,
  }) {
    return ServerRuntimeNetwork(
      proxy: proxy ?? this.proxy,
      socks5Proxy: socks5Proxy ?? this.socks5Proxy,
      dohEnabled: dohEnabled ?? this.dohEnabled,
      dohProviders: dohProviders ?? this.dohProviders,
      tlsVerify: tlsVerify ?? this.tlsVerify,
      allowPrivateNetwork: allowPrivateNetwork ?? this.allowPrivateNetwork,
      requestsBlocked: requestsBlocked ?? this.requestsBlocked,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ServerRuntimeNetwork &&
      other.proxy == proxy &&
      other.socks5Proxy == socks5Proxy &&
      other.dohEnabled == dohEnabled &&
      other.tlsVerify == tlsVerify &&
      other.allowPrivateNetwork == allowPrivateNetwork &&
      other.requestsBlocked == requestsBlocked &&
      other.dohProviders.length == dohProviders.length &&
      other.dohProviders.indexed.every(
        (entry) => dohProviders[entry.$1] == entry.$2,
      );

  @override
  int get hashCode => Object.hash(
    proxy,
    socks5Proxy,
    dohEnabled,
    tlsVerify,
    allowPrivateNetwork,
    requestsBlocked,
    Object.hashAll(dohProviders),
  );

  @override
  String toString() =>
      'ServerRuntimeNetwork(proxy: $proxy, socks5Proxy: $socks5Proxy, '
      'dohEnabled: $dohEnabled, tlsVerify: $tlsVerify, '
      'allowPrivateNetwork: $allowPrivateNetwork, '
      'requestsBlocked: $requestsBlocked)';
}

/// 服务端下载库里的章节摘要。
class ServerDownloadedChapterSummary {
  const ServerDownloadedChapterSummary({
    required this.key,
    required this.title,
    required this.order,
    required this.pageCount,
  });

  final String key;
  final String title;
  final int order;
  final int pageCount;

  factory ServerDownloadedChapterSummary.fromJson(Map<String, dynamic> json) {
    return ServerDownloadedChapterSummary(
      key: _string(json['key']),
      title: _string(json['title']),
      order: _int(json['order']),
      pageCount: _int(json['pageCount']),
    );
  }
}

/// 服务端下载库里的一本漫画（`GET /api/v1/downloads/comics/{source}/{comicId}`）。
class ServerDownloadedComic {
  const ServerDownloadedComic({
    required this.source,
    required this.comicId,
    required this.title,
    required this.description,
    required this.cover,
    required this.creator,
    required this.titleMeta,
    required this.metadata,
    required this.totalViews,
    required this.totalLikes,
    required this.totalComments,
    required this.isFavourite,
    required this.isLiked,
    required this.allowComment,
    required this.allowLike,
    required this.allowFavorite,
    required this.allowDownload,
    required this.storageRoot,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.downloadedAtMs,
    required this.chapterCount,
    required this.pageCount,
    required this.chapters,
  });

  final String source;
  final String comicId;
  final String title;
  final String description;
  final Object? cover;
  final Object? creator;
  final Object? titleMeta;
  final Object? metadata;
  final int totalViews;
  final int totalLikes;
  final int totalComments;
  final bool isFavourite;
  final bool isLiked;
  final bool allowComment;
  final bool allowLike;
  final bool allowFavorite;
  final bool allowDownload;
  final String storageRoot;
  final int createdAtMs;
  final int updatedAtMs;
  final int downloadedAtMs;
  final int chapterCount;
  final int pageCount;
  final List<ServerDownloadedChapterSummary> chapters;

  String get uniqueKey => '$source:$comicId';

  /// 按章节逻辑 key 找摘要。
  ServerDownloadedChapterSummary? findChapter(String chapterKey) {
    final wanted = chapterKey.trim();
    if (wanted.isEmpty) return null;
    for (final chapter in chapters) {
      if (chapter.key == wanted) return chapter;
    }
    return null;
  }

  /// 按 order 找摘要（阅读入口只拿得到 order）。
  ServerDownloadedChapterSummary? findChapterByOrder(int order) {
    for (final chapter in chapters) {
      if (chapter.order == order) return chapter;
    }
    return null;
  }

  factory ServerDownloadedComic.fromJson(Map<String, dynamic> json) {
    final rawChapters = (json['chapters'] as List?) ?? const [];
    return ServerDownloadedComic(
      source: _string(json['source']),
      comicId: _string(json['comicId']),
      title: _string(json['title']),
      description: _string(json['description']),
      cover: json['cover'],
      creator: json['creator'],
      titleMeta: json['titleMeta'],
      metadata: json['metadata'],
      totalViews: _int(json['totalViews']),
      totalLikes: _int(json['totalLikes']),
      totalComments: _int(json['totalComments']),
      isFavourite: _bool(json['isFavourite']),
      isLiked: _bool(json['isLiked']),
      allowComment: _bool(json['allowComment']),
      allowLike: _bool(json['allowLike']),
      allowFavorite: _bool(json['allowFavorite']),
      allowDownload: _bool(json['allowDownload']),
      storageRoot: _string(json['storageRoot']),
      createdAtMs: _int(json['createdAt']),
      updatedAtMs: _int(json['updatedAt']),
      downloadedAtMs: _int(json['downloadedAt']),
      chapterCount: _int(json['chapterCount']),
      pageCount: _int(json['pageCount']),
      chapters: rawChapters
          .whereType<Map>()
          .map(
            (entry) => ServerDownloadedChapterSummary.fromJson(
              Map<String, dynamic>.from(entry),
            ),
          )
          .toList(),
    );
  }
}

/// 服务端章节里的一页：`assetUrl` 是已经带好查询参数的相对地址。
class ServerDownloadPage {
  const ServerDownloadPage({
    required this.index,
    required this.url,
    required this.path,
    required this.assetUrl,
  });

  final int index;
  final String url;
  final String path;
  final String assetUrl;

  /// `assetUrl` 里的 `path` 参数就是服务端的资产 key（可能与 [path] 不同，
  /// 同章重名时服务端会加页序号前缀），取它才能正确命中磁盘文件。
  String get assetKey =>
      Uri.tryParse(assetUrl)?.queryParameters['path']?.trim() ?? path;

  /// `assetUrl` 里的 `chapterId` 参数（服务端章节 key）。
  String get assetChapterId =>
      Uri.tryParse(assetUrl)?.queryParameters['chapterId']?.trim() ?? '';

  factory ServerDownloadPage.fromJson(Map<String, dynamic> json) {
    return ServerDownloadPage(
      index: _int(json['index']),
      url: _string(json['url']),
      path: _string(json['path']),
      assetUrl: _string(json['assetUrl']),
    );
  }
}

/// `GET /api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}`
class ServerDownloadedChapter {
  const ServerDownloadedChapter({
    required this.source,
    required this.comicId,
    required this.comicTitle,
    required this.key,
    required this.title,
    required this.order,
    required this.pageCount,
    required this.pages,
  });

  final String source;
  final String comicId;
  final String comicTitle;
  final String key;
  final String title;
  final int order;
  final int pageCount;
  final List<ServerDownloadPage> pages;

  /// 按资源 path 找页；`path` 是插件返回的原始图片路径。
  ServerDownloadPage? findPage(String path) {
    final wanted = path.trim();
    if (wanted.isEmpty) return null;
    for (final page in pages) {
      if (page.path == wanted) return page;
    }
    for (final page in pages) {
      if (page.path.trim() == wanted) return page;
    }
    return null;
  }

  factory ServerDownloadedChapter.fromJson(Map<String, dynamic> json) {
    final chapter = Map<String, dynamic>.from(
      (json['chapter'] as Map?) ?? const <String, dynamic>{},
    );
    final rawPages = (chapter['pages'] as List?) ?? const [];
    return ServerDownloadedChapter(
      source: _string(json['source']),
      comicId: _string(json['comicId']),
      comicTitle: _string(json['comicTitle']),
      key: _string(chapter['key']),
      title: _string(chapter['title']),
      order: _int(chapter['order']),
      pageCount: _int(chapter['pageCount']),
      pages: rawPages
          .whereType<Map>()
          .map(
            (entry) =>
                ServerDownloadPage.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }
}

/// 资产请求结果；命中 `304` 时 [notModified] 为 true 且 [bytes] 为空。
class DownloadAssetResponse {
  const DownloadAssetResponse({
    required this.bytes,
    required this.etag,
    required this.notModified,
    required this.statusCode,
  });

  final Uint8List bytes;
  final String etag;
  final bool notModified;
  final int statusCode;

  bool get isEmpty => bytes.isEmpty;
}

/// 服务端下载任务（`GET /api/v1/downloads/tasks` 的 `TaskView`）。
class ServerDownloadTaskView {
  const ServerDownloadTaskView({
    required this.key,
    required this.source,
    required this.comicId,
    required this.title,
    required this.chapters,
    required this.status,
    required this.doneChapters,
    required this.totalChapters,
    required this.pagesDone,
    required this.error,
    required this.createdAtMs,
    required this.startedAtMs,
    required this.finishedAtMs,
  });

  final String key;
  final String source;
  final String comicId;
  final String title;
  final List<String> chapters;

  /// `queued` / `running` / `completed` / `failed` / `cancelled`。
  final String status;
  final int doneChapters;
  final int totalChapters;
  final int pagesDone;
  final String? error;
  final int createdAtMs;
  final int? startedAtMs;
  final int? finishedAtMs;

  bool get isActive => status == 'queued' || status == 'running';

  bool get isRunning => status == 'running';

  bool get isFailed => status == 'failed';

  bool get isCancelled => status == 'cancelled';

  bool get isCompleted => status == 'completed';

  /// 章节级进度比例；未拿到总章节数时返回 null。
  double? get chapterProgress {
    if (totalChapters <= 0) return null;
    return (doneChapters / totalChapters).clamp(0.0, 1.0).toDouble();
  }

  DateTime? get createdAt => createdAtMs <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(createdAtMs);

  factory ServerDownloadTaskView.fromJson(Map<String, dynamic> json) {
    final rawChapters = (json['chapters'] as List?) ?? const [];
    return ServerDownloadTaskView(
      key: _string(json['key']),
      source: _string(json['source']),
      comicId: _string(json['comicId']),
      title: _string(json['title']),
      chapters: rawChapters.map((entry) => entry?.toString() ?? '').toList(),
      status: _string(json['status']).toLowerCase(),
      doneChapters: _int(json['doneChapters']),
      totalChapters: _int(json['totalChapters']),
      pagesDone: _int(json['pagesDone']),
      error: json['error']?.toString(),
      createdAtMs: _int(json['createdAt']),
      startedAtMs: _intOrNull(json['startedAt']),
      finishedAtMs: _intOrNull(json['finishedAt']),
    );
  }
}

/// 服务端同步模式（`POST /api/v1/sync/run` 的 `mode`）。
class ServerSyncMode {
  const ServerSyncMode._();

  /// 常规同步：下拉 → 合并 → 上传。
  static const String auto = 'auto';

  /// 手动上传：漫画数据覆盖云端，设置 / 插件走合并。
  static const String upload = 'upload';

  /// 强制覆盖上传：跳过解密预检，直接以本机为准覆盖云端。
  static const String forceUpload = 'forceUpload';

  /// 手动下载：把云端数据合并到本机，不回传。
  static const String download = 'download';

  /// 只做连接测试。
  static const String test = 'test';
}

/// 服务端同步失败的结构化原因（对应 `error.reason`）。
class ServerSyncReason {
  const ServerSyncReason._();

  /// 云端数据无法用当前密钥解密：UI 应提示检查密钥或改用强制覆盖上传。
  static const String decryptionFailed = 'sync_decryption_failed';

  /// 服务端已有同步在跑。
  static const String alreadyRunning = 'sync_already_running';

  /// 服务端还没配置同步服务。
  static const String notConfigured = 'sync_not_configured';
}

/// 服务端同步失败。
///
/// 与 [BreezeServerException] 分开，是为了让 UI 能直接用
/// [isDecryptionFailure] 决定「是否弹出强制覆盖确认」，而不是匹配文案。
class ServerSyncException implements Exception {
  const ServerSyncException(this.message, {this.reason, this.statusCode});

  final String message;
  final String? reason;
  final int? statusCode;

  /// 云端数据无法用当前密钥解密。
  bool get isDecryptionFailure => reason == ServerSyncReason.decryptionFailed;

  /// 服务端已有同步在跑。
  bool get isAlreadyRunning => reason == ServerSyncReason.alreadyRunning;

  /// 服务端还没配置同步服务。
  bool get isNotConfigured => reason == ServerSyncReason.notConfigured;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' [$statusCode]';
    return 'breeze-server sync$status: $message';
  }
}

/// `GET /api/v1/sync/status` 的响应。
class ServerSyncStatus {
  const ServerSyncStatus({
    this.running = false,
    this.lastStatus = 'never',
    this.lastError,
    this.lastSyncedAt,
    this.lastMode,
    this.lastSummary,
    this.deviceId = '',
    this.configured = false,
    this.autoSync = false,
    this.intervalSeconds = 0,
    this.service = 'none',
    this.syncSettings = false,
    this.syncPlugins = false,
  });

  /// 是否有同步在跑。
  final bool running;

  /// `never` / `running` / `succeeded` / `failed`。
  final String lastStatus;
  final String? lastError;

  /// 最近一次成功的 UTC 毫秒时间戳。
  final int? lastSyncedAt;
  final String? lastMode;
  final Map<String, dynamic>? lastSummary;

  /// 服务端的同步设备 ID（版本向量来源）。
  final String deviceId;

  /// 服务端是否已配置同步服务。
  final bool configured;

  /// 服务端后台自动同步是否已启用（已配置 + 开关打开）。
  final bool autoSync;

  /// 自动同步间隔（秒）；未配置时为 0。
  final int intervalSeconds;

  /// `none` / `webdav` / `s3`。
  final String service;
  final bool syncSettings;
  final bool syncPlugins;

  DateTime? get lastSyncedAtTime => lastSyncedAt == null || lastSyncedAt! <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(lastSyncedAt!);

  bool get hasSucceeded => lastStatus == 'succeeded';
  bool get hasFailed => lastStatus == 'failed';

  factory ServerSyncStatus.fromJson(Map<String, dynamic> json) {
    final summary = json['lastSummary'];
    return ServerSyncStatus(
      running: _bool(json['running']),
      lastStatus: _string(json['lastStatus']).isEmpty
          ? 'never'
          : _string(json['lastStatus']),
      lastError: _string(json['lastError']).isEmpty
          ? null
          : _string(json['lastError']),
      lastSyncedAt: _intOrNull(json['lastSyncedAt']),
      lastMode: _string(json['lastMode']).isEmpty
          ? null
          : _string(json['lastMode']),
      lastSummary: summary is Map ? Map<String, dynamic>.from(summary) : null,
      deviceId: _string(json['deviceId']),
      configured: _bool(json['configured']),
      autoSync: _bool(json['autoSync']),
      intervalSeconds: _int(json['intervalSeconds']),
      service: _string(json['service']).isEmpty
          ? 'none'
          : _string(json['service']),
      syncSettings: _bool(json['syncSettings']),
      syncPlugins: _bool(json['syncPlugins']),
    );
  }
}

/// `POST /api/v1/sync/run` 的响应。
class ServerSyncRunResult {
  const ServerSyncRunResult({
    this.status = const ServerSyncStatus(),
    this.summary = const <String, dynamic>{},
  });

  final ServerSyncStatus status;
  final Map<String, dynamic> summary;

  /// 本次是否上传了新的漫画数据。
  bool get comicUploaded => summary['comicUploaded'] == true;

  /// 合并进服务端的漫画记录数。
  int get comicMergedRecords => _int(summary['comicMergedRecords']);
}

/// 服务端导出的备份文件。
class ServerBackupFile {
  const ServerBackupFile({required this.bytes, this.fileName = ''});

  final Uint8List bytes;

  /// 服务端 `Content-Disposition` 里的文件名；解析不到时为空串。
  final String fileName;

  bool get isEmpty => bytes.isEmpty;
}

/// `POST /api/v1/backup/import` 的结果。
class ServerBackupImportResult {
  const ServerBackupImportResult({
    this.restored = false,
    this.restoreDownloads = true,
    this.restoredGlobalSetting = false,
  });

  final bool restored;
  final bool restoreDownloads;

  /// 备份里带了全局设置并在服务端生效（客户端应重新拉取设置）。
  final bool restoredGlobalSetting;
}

/// `breeze-server` HTTP 客户端。
///
/// [httpClient] 可注入，测试里替换成 `MockClient` 即可完全离线验证。
class BreezeServerClient {
  BreezeServerClient({
    required this.baseUrl,
    http.Client? httpClient,
    bool? ownsHttpClient,
    this.requestTimeout = const Duration(seconds: 20),
  }) : _http = httpClient ?? http.Client(),
       _ownsClient = ownsHttpClient ?? httpClient == null;

  /// 用户配置的服务器地址（已规范化）。
  final String baseUrl;
  final Duration requestTimeout;

  final http.Client _http;
  final bool _ownsClient;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  void close() {
    if (_ownsClient) _http.close();
  }

  // ---------------- 健康检查 ----------------

  /// `GET /api/v1/health`
  Future<BreezeServerHealth> health() async {
    final json = await _getJson('$breezeServerApiPrefix/health');
    return BreezeServerHealth.fromJson(json);
  }

  // ---------------- 运行时网络配置 ----------------

  /// `GET /api/v1/runtime/network`
  Future<ServerRuntimeNetwork> getRuntimeNetwork() async {
    final json = await _getJson('$breezeServerApiPrefix/runtime/network');
    final network = json['network'];
    if (network is! Map) return const ServerRuntimeNetwork();
    return ServerRuntimeNetwork.fromJson(Map<String, dynamic>.from(network));
  }

  /// `PUT /api/v1/runtime/network`
  ///
  /// 服务端按字段合并，因此提交完整快照也只会覆盖出现的键；返回生效后的配置。
  Future<ServerRuntimeNetwork> updateRuntimeNetwork(
    ServerRuntimeNetwork network,
  ) async {
    final response = await _putJson(
      '$breezeServerApiPrefix/runtime/network',
      network.toJson(),
    );
    final json = _decodeJsonObject(response);
    final applied = json['network'];
    if (applied is! Map) return const ServerRuntimeNetwork();
    return ServerRuntimeNetwork.fromJson(Map<String, dynamic>.from(applied));
  }

  // ---------------- 下载库 ----------------

  /// `GET /api/v1/downloads/comics`
  Future<List<ServerDownloadedComic>> listDownloadedComics({
    int limit = 100,
    int offset = 0,
  }) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/downloads/comics',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    final items = (json['items'] as List?) ?? const [];
    return items
        .whereType<Map>()
        .map(
          (entry) =>
              ServerDownloadedComic.fromJson(Map<String, dynamic>.from(entry)),
        )
        .toList();
  }

  /// `GET /api/v1/downloads/comics/{source}/{comicId}`；不存在返回 null。
  Future<ServerDownloadedComic?> getDownloadedComic(
    String source,
    String comicId,
  ) async {
    try {
      final json = await _getJson(
        '$breezeServerApiPrefix/downloads/comics/'
        '${_seg(source)}/${_seg(comicId)}',
      );
      final comic = json['comic'];
      if (comic is! Map) return null;
      return ServerDownloadedComic.fromJson(Map<String, dynamic>.from(comic));
    } on BreezeServerException catch (error) {
      if (error.isNotFound) return null;
      rethrow;
    }
  }

  /// `GET /api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}`
  Future<ServerDownloadedChapter?> getDownloadedChapter(
    String source,
    String comicId,
    String chapterKey,
  ) async {
    try {
      final json = await _getJson(
        '$breezeServerApiPrefix/downloads/comics/'
        '${_seg(source)}/${_seg(comicId)}/chapters/${_seg(chapterKey)}',
      );
      return ServerDownloadedChapter.fromJson(json);
    } on BreezeServerException catch (error) {
      if (error.isNotFound) return null;
      rethrow;
    }
  }

  /// `DELETE /api/v1/downloads/comics/{source}/{comicId}`
  Future<bool> deleteDownloadedComic(String source, String comicId) async {
    return _delete(
      '$breezeServerApiPrefix/downloads/comics/'
      '${_seg(source)}/${_seg(comicId)}',
    );
  }

  /// `DELETE /api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}`
  Future<bool> deleteDownloadedChapter(
    String source,
    String comicId,
    String chapterKey,
  ) async {
    return _delete(
      '$breezeServerApiPrefix/downloads/comics/'
      '${_seg(source)}/${_seg(comicId)}/chapters/${_seg(chapterKey)}',
    );
  }

  // ---------------- 资产 ----------------

  /// 组装 `GET /api/v1/downloads/assets` 的完整地址。
  ///
  /// 返回空串表示 [baseUrl] 不可用。
  String buildAssetUrl({
    required String source,
    required String comicId,
    required String chapterId,
    required String path,
    String? etag,
  }) {
    final assetEtag = (etag ?? '').trim();
    final uri = buildServerApiUri(
      baseUrl,
      '$breezeServerApiPrefix/downloads/assets',
      <String, String?>{
        'source': source.trim(),
        'comicId': comicId.trim(),
        'chapterId': chapterId.trim(),
        'path': path.trim(),
        if (assetEtag.isNotEmpty) 'etag': assetEtag,
      },
    );
    return uri?.toString() ?? '';
  }

  /// `GET /api/v1/downloads/assets?source=&comicId=&chapterId=&path=`
  ///
  /// 命中 `304` 时返回 [DownloadAssetResponse.notModified] 为 true 的结果，
  /// 调用方直接复用本地缓存即可。
  Future<DownloadAssetResponse> fetchDownloadAsset({
    required String source,
    required String comicId,
    required String chapterId,
    required String path,
    String? etag,
  }) async {
    final uri = _requireUri('$breezeServerApiPrefix/downloads/assets', {
      'source': source.trim(),
      'comicId': comicId.trim(),
      'chapterId': chapterId.trim(),
      'path': path.trim(),
    });
    final request = http.Request('GET', uri);
    final trimmedEtag = (etag ?? '').trim();
    if (trimmedEtag.isNotEmpty) {
      request.headers['If-None-Match'] = trimmedEtag;
    }
    final response = await _http.send(request).timeout(requestTimeout);
    final bytes = await response.stream.toBytes().timeout(requestTimeout);
    if (response.statusCode == 304) {
      return DownloadAssetResponse(
        bytes: Uint8List(0),
        etag: trimmedEtag,
        notModified: true,
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BreezeServerException(
        _describeFailure(response.statusCode, bytes),
        statusCode: response.statusCode,
      );
    }
    if (bytes.isEmpty) {
      throw const BreezeServerException('asset response is empty');
    }
    return DownloadAssetResponse(
      bytes: bytes,
      etag: (response.headers['etag'] ?? '').trim(),
      notModified: false,
      statusCode: response.statusCode,
    );
  }

  // ---------------- 流式导出 ----------------

  /// `GET /api/v1/downloads/comics/{source}/{comicId}/export?format=zip|cbz`
  ///
  /// 返回 `StreamedResponse` 以便直接把字节流写到目标文件，不做整包缓存。
  Future<http.StreamedResponse> openExportStream({
    required String source,
    required String comicId,
    String format = 'zip',
    List<String> chapters = const [],
  }) async {
    final selected = chapters
        .map((chapter) => chapter.trim())
        .where((chapter) => chapter.isNotEmpty)
        .toList();
    final uri = _requireUri(
      '$breezeServerApiPrefix/downloads/comics/'
      '${_seg(source)}/${_seg(comicId)}/export',
      {
        'format': format.trim().isEmpty ? 'zip' : format.trim(),
        if (selected.isNotEmpty) 'chapters': selected.join(','),
      },
    );
    final request = http.Request('GET', uri);
    final response = await _http.send(request).timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = await response.stream.toBytes().timeout(requestTimeout);
      throw BreezeServerException(
        _describeFailure(response.statusCode, body),
        statusCode: response.statusCode,
      );
    }
    return response;
  }

  // ---------------- 下载队列 ----------------

  /// `GET /api/v1/downloads/tasks`
  Future<List<ServerDownloadTaskView>> listDownloadTasks() async {
    final json = await _getJson('$breezeServerApiPrefix/downloads/tasks');
    final items = (json['items'] as List?) ?? const [];
    return items
        .whereType<Map>()
        .map(
          (entry) =>
              ServerDownloadTaskView.fromJson(Map<String, dynamic>.from(entry)),
        )
        .toList();
  }

  /// `POST /api/v1/downloads/tasks`
  ///
  /// 服务端对同一本漫画只有一个任务；已在队列 / 运行中时返回既有任务，
  /// 此时 [ServerDownloadTaskView.chapters] 是**服务端当前**的章节集合，
  /// 调用方需要自己判断是否要追加（见 `RemoteDownloadBackend.enqueue`）。
  Future<ServerDownloadTaskView> enqueueDownloadTask({
    required String source,
    required String comicId,
    String? title,
    List<String> chapters = const [],
    bool? deobfuscate,
    int? imageTimeoutMs,
  }) async {
    final wantedTitle = (title ?? '').trim();
    final body = <String, dynamic>{
      'source': source.trim(),
      'comicId': comicId.trim(),
      'chapters': chapters
          .map((chapter) => chapter.trim())
          .where((chapter) => chapter.isNotEmpty)
          .toList(),
    };
    if (wantedTitle.isNotEmpty) body['title'] = wantedTitle;
    if (deobfuscate != null) body['deobfuscate'] = deobfuscate;
    if (imageTimeoutMs != null) body['imageTimeoutMs'] = imageTimeoutMs;
    final json = await _postJson(
      '$breezeServerApiPrefix/downloads/tasks',
      body,
    );
    final task = json['task'];
    if (task is! Map) {
      throw const BreezeServerException('enqueue response missing task');
    }
    return ServerDownloadTaskView.fromJson(Map<String, dynamic>.from(task));
  }

  /// `POST /api/v1/downloads/tasks/{taskKey}/cancel`
  Future<ServerDownloadTaskView> cancelDownloadTask(String taskKey) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/downloads/tasks/${_seg(taskKey)}/cancel',
      const <String, dynamic>{},
    );
    final task = json['task'];
    if (task is! Map) {
      throw const BreezeServerException('cancel response missing task');
    }
    return ServerDownloadTaskView.fromJson(Map<String, dynamic>.from(task));
  }

  /// `POST /api/v1/downloads/tasks/{taskKey}/retry`
  Future<ServerDownloadTaskView> retryDownloadTask(String taskKey) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/downloads/tasks/${_seg(taskKey)}/retry',
      const <String, dynamic>{},
    );
    final task = json['task'];
    if (task is! Map) {
      throw const BreezeServerException('retry response missing task');
    }
    return ServerDownloadTaskView.fromJson(Map<String, dynamic>.from(task));
  }

  /// `DELETE /api/v1/downloads/tasks/{taskKey}`
  Future<bool> deleteDownloadTask(String taskKey) async {
    return _delete('$breezeServerApiPrefix/downloads/tasks/${_seg(taskKey)}');
  }

  // ---------------- 通用用户数据（九张表共用端点） ----------------

  /// `GET /api/v1/{collection}?includeDeleted=&limit=&offset=`
  Future<List<Map<String, dynamic>>> listCollection(
    String collection, {
    bool includeDeleted = false,
    int? limit,
    int? offset,
  }) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/$collection',
      query: {
        if (includeDeleted) 'includeDeleted': 'true',
        if (limit != null) 'limit': '$limit',
        if (offset != null) 'offset': '$offset',
      },
    );
    final items = (json['items'] as List?) ?? const [];
    return <Map<String, dynamic>>[
      for (final item in items.whereType<Map>())
        Map<String, dynamic>.from(item),
    ];
  }

  /// `GET /api/v1/{collection}/{key}`；不存在返回 null。
  Future<Map<String, dynamic>?> getCollectionItem(
    String collection,
    String key,
  ) async {
    try {
      final json = await _getJson(
        '$breezeServerApiPrefix/$collection/${_seg(key)}',
      );
      final item = json['item'];
      return item is Map ? Map<String, dynamic>.from(item) : null;
    } on BreezeServerException catch (error) {
      if (error.isNotFound) return null;
      rethrow;
    }
  }

  /// `PUT /api/v1/{collection}/{key}`；返回是否新建（服务端 `201`）。
  Future<bool> putCollectionItem(
    String collection,
    String key,
    Map<String, dynamic> item,
  ) async {
    final response = await _putJson(
      '$breezeServerApiPrefix/$collection/${_seg(key)}',
      item,
    );
    return response.statusCode == 201;
  }

  /// `DELETE /api/v1/{collection}/{key}`；不存在返回 false。
  Future<bool> deleteCollectionItem(String collection, String key) =>
      _delete('$breezeServerApiPrefix/$collection/${_seg(key)}');

  // ---------------- 插件元数据与配置 ----------------

  /// `GET /api/v1/plugins?includeDeleted=`
  Future<List<ServerPluginInfo>> listPlugins({
    bool includeDeleted = false,
  }) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/plugins',
      query: {if (includeDeleted) 'includeDeleted': 'true'},
    );
    final items = (json['items'] as List?) ?? const [];
    return <ServerPluginInfo>[
      for (final item in items.whereType<Map>())
        ServerPluginInfo.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// `POST /api/v1/plugins/install`
  Future<ServerPluginInfo> installPlugin({
    required String uuid,
    String script = '',
    String? name,
    String? version,
    String? revision,
    bool debug = false,
    String? debugUrl,
  }) async {
    final json = await _postJson('$breezeServerApiPrefix/plugins/install', {
      'uuid': uuid,
      'script': script,
      'name': ?name,
      'version': ?version,
      'revision': ?revision,
      'debug': debug,
      'debugUrl': ?debugUrl,
    });
    return _pluginFromResponse(json, 'install');
  }

  /// `PATCH /api/v1/plugins/{uuid}`
  Future<ServerPluginInfo> patchPlugin(
    String uuid,
    Map<String, dynamic> patch,
  ) async {
    final response = await _patchJson(
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}',
      patch,
    );
    final json = _decodeJsonObject(response);
    return _pluginFromResponse(json, 'patch');
  }

  /// `DELETE /api/v1/plugins/{uuid}`（软删除 + 释放 runtime）
  Future<bool> deletePlugin(String uuid) =>
      _delete('$breezeServerApiPrefix/plugins/${_seg(uuid)}');

  // ---------------- 插件远端抓取代理 ----------------

  /// `POST /api/v1/plugins/fetch-url`
  ///
  /// 由服务端代抓远端资源（服务端代理 / DoH / TLS 生效，Web 端不再受第三方
  /// CORS 限制）。[acceptErrorStatus] 为 true 时非 2xx 也会原样返回状态码与
  /// 正文，便于调用方按状态码降级（GitHub Release 的 404 / 限流判定）。
  Future<ServerPluginFetchResult> fetchPluginRemoteUrl({
    required String url,
    List<String> fallbackUrls = const <String>[],
    Map<String, String> headers = const <String, String>{},
    Duration? timeout,
    bool acceptErrorStatus = false,
  }) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/plugins/fetch-url',
      <String, dynamic>{
        'url': url.trim(),
        if (fallbackUrls.isNotEmpty)
          'urls': <String>[
            for (final item in fallbackUrls)
              if (item.trim().isNotEmpty) item.trim(),
          ],
        if (headers.isNotEmpty) 'headers': headers,
        'acceptErrorStatus': acceptErrorStatus,
      },
      timeout: timeout,
    );
    return ServerPluginFetchResult.fromJson(json);
  }

  /// `GET /api/v1/plugins/cloud-list`
  ///
  /// [sourceUrl] 为空时服务端走完整降级链（自建接口 → CDN 镜像 → 直链候选）。
  Future<ServerCloudPluginList> fetchCloudPluginList({
    String sourceUrl = '',
    Duration? timeout,
  }) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/plugins/cloud-list',
      query: <String, String?>{
        if (sourceUrl.trim().isNotEmpty) 'sourceUrl': sourceUrl.trim(),
      },
      timeout: timeout,
    );
    return ServerCloudPluginList.fromJson(json);
  }

  /// `POST /api/v1/plugins/check-update`
  ///
  /// 服务端按 npmName → updateUrl 的顺序解析远端版本。
  Future<ServerPluginUpdateCheck> checkPluginUpdate({
    String npmName = '',
    String updateUrl = '',
    Duration? timeout,
  }) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/plugins/check-update',
      <String, dynamic>{
        'npmName': npmName.trim(),
        'updateUrl': updateUrl.trim(),
      },
      timeout: timeout,
    );
    return ServerPluginUpdateCheck.fromJson(json);
  }

  /// `POST /api/v1/plugins/inspect`
  ///
  /// 服务端用一次性 runtime 跑插件 `getInfo`，返回解析后的 JSON。
  /// Web 端没有本地 QJS，安装 / 更新插件时只能这样拿 uuid 与版本。
  Future<Map<String, dynamic>> inspectPluginScript(
    String script, {
    Duration? timeout,
  }) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/plugins/inspect',
      <String, dynamic>{'script': script},
      timeout: timeout,
    );
    final info = json['info'];
    if (info is! Map) {
      throw const BreezeServerException('inspect response missing info');
    }
    return Map<String, dynamic>.from(info);
  }

  // ---------------- 服务端存储 ----------------

  /// `GET /api/v1/storage/stats`
  Future<ServerStorageStats> getStorageStats({Duration? timeout}) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/storage/stats',
      timeout: timeout,
    );
    return ServerStorageStats.fromJson(json);
  }

  /// `POST /api/v1/storage/clear-cache`
  ///
  /// 只清服务端缓存 / 临时目录，下载资产与数据库不动。
  Future<ServerCacheClearResult> clearServerCache({Duration? timeout}) async {
    final json = await _postJson(
      '$breezeServerApiPrefix/storage/clear-cache',
      const <String, dynamic>{},
      timeout: timeout,
    );
    return ServerCacheClearResult.fromJson(json);
  }

  /// `GET /api/v1/plugins/{uuid}/config`
  Future<Map<String, dynamic>> getPluginConfig(String uuid) async {
    final json = await _getJson(
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}/config',
    );
    final config = json['config'];
    return config is Map ? Map<String, dynamic>.from(config) : const {};
  }

  /// `PUT /api/v1/plugins/{uuid}/config`
  Future<Map<String, dynamic>> putPluginConfig(
    String uuid,
    Map<String, dynamic> config,
  ) async {
    final response = await _putJson(
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}/config',
      <String, dynamic>{'config': config},
    );
    final json = _decodeJsonObject(response);
    final saved = json['config'];
    return saved is Map ? Map<String, dynamic>.from(saved) : const {};
  }

  // ---------------- 插件调用与在线代理 ----------------

  /// `POST /api/v1/plugins/{uuid}/call`
  ///
  /// JSON 返回时把 `data` 重新编码成 UTF-8（与 FRB `QjsCallResult.bytes`
  /// 语义一致），二进制返回时直接透传。
  Future<ServerPluginCallResult> callPlugin({
    required String uuid,
    required String fnPath,
    String argsJson = '{}',
    String? runtimeName,
  }) async {
    final uri = _requireUri(
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}/call',
    );
    final request = http.Request('POST', uri)
      ..headers['content-type'] = 'application/json; charset=utf-8'
      ..body = jsonEncode(<String, dynamic>{
        'fnPath': fnPath,
        'args': decodePluginArgs(argsJson),
        if (runtimeName != null && runtimeName.trim().isNotEmpty)
          'runtimeName': runtimeName.trim(),
      });
    final response = await _http.send(request).timeout(requestTimeout);
    final body = await response.stream.toBytes().timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BreezeServerException(
        _describeFailure(response.statusCode, body),
        statusCode: response.statusCode,
        code: _errorCode(body),
      );
    }
    final contentType = response.headers['content-type'] ?? '';
    if (!contentType.contains('application/json') || body.isEmpty) {
      return ServerPluginCallResult(source: uuid, bytes: body);
    }
    final decoded = jsonDecode(utf8.decode(body));
    if (decoded is Map && decoded.containsKey('data')) {
      return ServerPluginCallResult(
        source: decoded['source']?.toString() ?? uuid,
        bytes: Uint8List.fromList(utf8.encode(jsonEncode(decoded['data']))),
      );
    }
    return ServerPluginCallResult(source: uuid, bytes: body);
  }

  /// 通过服务端插件图片路由取图，并保留上游 HTTP 元数据。
  Future<http.Response> fetchPluginImage({
    required String uuid,
    required String url,
    int? timeoutMs,
    String? runtimeName,
  }) async {
    final uri = buildServerApiUri(
      baseUrl,
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}/image',
      <String, String?>{
        'url': url.trim(),
        if (timeoutMs != null && timeoutMs > 0) 'timeoutMs': '$timeoutMs',
        if (runtimeName != null && runtimeName.trim().isNotEmpty)
          'runtimeName': runtimeName.trim(),
      },
    );
    if (uri == null) throw StateError('breeze-server baseUrl is invalid');
    final request = http.Request('GET', uri);
    final response = await _http.send(request).timeout(requestTimeout);
    return http.Response.bytes(
      await response.stream.toBytes().timeout(requestTimeout),
      response.statusCode,
      headers: response.headers,
      request: response.request,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  /// 组装 `GET /api/v1/plugins/{uuid}/image?url=&deobfuscate=&timeoutMs=`。
  ///
  /// 返回空串表示 [baseUrl] 不可用。
  String buildPluginImageProxyUrl({
    required String uuid,
    required String url,
    bool? deobfuscate,
    int? timeoutMs,
    String? runtimeName,
  }) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    final uri = buildServerApiUri(
      baseUrl,
      '$breezeServerApiPrefix/plugins/${_seg(uuid)}/image',
      <String, String?>{
        'url': trimmed,
        if (deobfuscate != null) 'deobfuscate': '$deobfuscate',
        if (timeoutMs != null && timeoutMs > 0) 'timeoutMs': '$timeoutMs',
        if (runtimeName != null && runtimeName.trim().isNotEmpty)
          'runtimeName': runtimeName.trim(),
      },
    );
    return uri?.toString() ?? '';
  }

  /// 组装 `GET /api/v1/downloads/comics/{source}/{comicId}/export`。
  ///
  /// Web 端直接把它交给浏览器下载，不在内存里缓存整包。
  String buildExportUrl({
    required String source,
    required String comicId,
    String format = 'zip',
    List<String> chapters = const <String>[],
  }) {
    final selected = chapters
        .map((chapter) => chapter.trim())
        .where((chapter) => chapter.isNotEmpty)
        .join(',');
    final uri = buildServerApiUri(
      baseUrl,
      '$breezeServerApiPrefix/downloads/comics/'
      '${_seg(source)}/${_seg(comicId)}/export',
      <String, String?>{
        'format': format.trim().isEmpty ? 'zip' : format.trim(),
        if (selected.isNotEmpty) 'chapters': selected,
      },
    );
    return uri?.toString() ?? '';
  }

  // ---------------- 云同步 ----------------

  /// `GET /api/v1/sync/status`
  Future<ServerSyncStatus> getSyncStatus() async {
    final json = await _getJson('$breezeServerApiPrefix/sync/status');
    final status = json['status'];
    if (status is! Map) {
      throw const BreezeServerException('sync status response missing status');
    }
    return ServerSyncStatus.fromJson(Map<String, dynamic>.from(status));
  }

  /// `POST /api/v1/sync/run`
  ///
  /// [mode] 取 `auto` / `upload` / `forceUpload` / `download` / `test`。
  /// 失败时抛 [ServerSyncException]，[ServerSyncException.isDecryptionFailure]
  /// 为真时 UI 应提示检查加密密钥或改用 [ServerSyncMode.forceUpload]。
  Future<ServerSyncRunResult> runServerSync({
    String mode = ServerSyncMode.auto,
    bool? syncSettings,
    bool? syncPlugins,
  }) async {
    final uri = _requireUri('$breezeServerApiPrefix/sync/run');
    final response = await _http
        .post(
          uri,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          body: jsonEncode(<String, dynamic>{
            'mode': mode,
            'syncSettings': ?syncSettings,
            'syncPlugins': ?syncPlugins,
          }),
        )
        .timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ServerSyncException(
        _describeFailure(response.statusCode, response.bodyBytes),
        statusCode: response.statusCode,
        reason: _errorReason(response.bodyBytes),
      );
    }
    final decoded = response.bodyBytes.isEmpty
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(
            jsonDecode(utf8.decode(response.bodyBytes)) as Map,
          );
    final status = decoded['status'];
    return ServerSyncRunResult(
      status: status is Map
          ? ServerSyncStatus.fromJson(Map<String, dynamic>.from(status))
          : const ServerSyncStatus(),
      summary: decoded['summary'] is Map
          ? Map<String, dynamic>.from(decoded['summary'] as Map)
          : const <String, dynamic>{},
    );
  }

  // ---------------- 数据备份 ----------------

  /// `GET /api/v1/backup/export?includeDownloads=`
  ///
  /// 返回整库 JSON 备份的字节与建议文件名（来自 `Content-Disposition`）。
  Future<ServerBackupFile> exportServerBackupBytes({
    bool includeDownloads = true,
  }) async {
    final uri = _requireUri('$breezeServerApiPrefix/backup/export', {
      'includeDownloads': '$includeDownloads',
    });
    final response = await _http.get(uri).timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BreezeServerException(
        _describeFailure(response.statusCode, response.bodyBytes),
        statusCode: response.statusCode,
        reason: _errorReason(response.bodyBytes),
      );
    }
    return ServerBackupFile(
      bytes: response.bodyBytes,
      fileName: _fileNameFromDisposition(
        response.headers['content-disposition'],
      ),
    );
  }

  /// `POST /api/v1/backup/import?restoreDownloads=`
  Future<ServerBackupImportResult> importServerBackupBytes(
    Uint8List bytes, {
    bool restoreDownloads = true,
  }) async {
    final uri = _requireUri('$breezeServerApiPrefix/backup/import', {
      'restoreDownloads': '$restoreDownloads',
    });
    final response = await _http
        .post(
          uri,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          body: bytes,
        )
        .timeout(requestTimeout);
    final json = _decodeJsonObject(response);
    return ServerBackupImportResult(
      restored: _bool(json['restored']),
      restoreDownloads: json['restoreDownloads'] == null
          ? restoreDownloads
          : _bool(json['restoreDownloads']),
      restoredGlobalSetting: _bool(json['restoredGlobalSetting']),
    );
  }

  // ---------------- 内部 ----------------

  Uri _requireUri(String path, [Map<String, String?>? query]) {
    final uri = buildServerApiUri(baseUrl, path, query);
    if (uri == null) {
      throw const BreezeServerException('server url is not configured');
    }
    return uri;
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, String?>? query,
    Duration? timeout,
  }) async {
    final uri = _requireUri(path, query);
    final response = await _http.get(uri).timeout(timeout ?? requestTimeout);
    return _decodeJsonObject(response);
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    Duration? timeout,
  }) async {
    final uri = _requireUri(path);
    final response = await _http
        .post(
          uri,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          body: jsonEncode(body),
        )
        .timeout(timeout ?? requestTimeout);
    return _decodeJsonObject(response);
  }

  Future<http.Response> _putJson(String path, Map<String, dynamic> body) async {
    final uri = _requireUri(path);
    return _http
        .put(
          uri,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          body: jsonEncode(body),
        )
        .timeout(requestTimeout);
  }

  Future<http.Response> _patchJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = _requireUri(path);
    return _http
        .patch(
          uri,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          body: jsonEncode(body),
        )
        .timeout(requestTimeout);
  }

  ServerPluginInfo _pluginFromResponse(
    Map<String, dynamic> json,
    String operation,
  ) {
    final plugin = json['plugin'];
    if (plugin is! Map) {
      throw BreezeServerException('$operation response missing plugin');
    }
    return ServerPluginInfo.fromJson(Map<String, dynamic>.from(plugin));
  }

  Future<bool> _delete(String path) async {
    final uri = _requireUri(path);
    final response = await _http.delete(uri).timeout(requestTimeout);
    if (response.statusCode == 404) return false;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BreezeServerException(
        _describeFailure(response.statusCode, response.bodyBytes),
        statusCode: response.statusCode,
      );
    }
    return true;
  }

  Map<String, dynamic> _decodeJsonObject(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BreezeServerException(
        _describeFailure(response.statusCode, response.bodyBytes),
        statusCode: response.statusCode,
        code: _errorCode(response.bodyBytes),
        reason: _errorReason(response.bodyBytes),
      );
    }
    if (response.bodyBytes.isEmpty) return const <String, dynamic>{};
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const BreezeServerException('unexpected response payload');
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// 服务端结构化错误原因（`error.reason`）。
  static String? _errorReason(Uint8List body) {
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map) return null;
      final error = decoded['error'];
      if (error is Map) {
        final reason = _string(error['reason']).trim();
        return reason.isEmpty ? null : reason;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// 从 `Content-Disposition` 里取文件名；优先 RFC 5987 的 `filename*`。
  static String _fileNameFromDisposition(String? header) {
    final value = (header ?? '').trim();
    if (value.isEmpty) return '';
    final extended = RegExp(r"filename\*=UTF-8''([^;]+)").firstMatch(value);
    if (extended != null) {
      try {
        return Uri.decodeComponent(extended.group(1)!.trim());
      } catch (_) {
        // 编码异常时退回 ASCII 版本。
      }
    }
    final plain = RegExp(r'filename="?([^";]+)"?').firstMatch(value);
    return plain?.group(1)?.trim() ?? '';
  }

  static int? _errorCode(Uint8List body) {
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map) return null;
      final error = decoded['error'];
      if (error is Map) return _intOrNull(error['code']);
    } catch (_) {
      return null;
    }
    return null;
  }

  static String _describeFailure(int statusCode, Uint8List body) {
    if (body.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(body));
        if (decoded is Map) {
          final error = decoded['error'];
          if (error is Map) {
            final message = _string(error['message']);
            if (message.isNotEmpty) return message;
          }
        }
      } catch (_) {
        // 非 JSON 错误体，退回通用文案。
      }
    }
    return 'HTTP $statusCode';
  }

  static String _seg(String value) => Uri.encodeComponent(value.trim());
}

String _string(Object? value) => value?.toString() ?? '';

int _int(Object? value) => _intOrNull(value) ?? 0;

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

bool _bool(Object? value) {
  if (value is bool) return value;
  final text = value?.toString().toLowerCase();
  return text == 'true' || text == '1';
}
