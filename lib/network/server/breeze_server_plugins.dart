/// `breeze-server` 的插件相关 DTO 与用户数据集合名。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 单独成文件是为了让 `breeze_server_client.dart` 只保留请求管线，
/// 纯数据类在 Web（`dart2wasm`）与原生平台都能直接复用。
library;

import 'dart:convert';
import 'dart:typed_data';

/// 用户数据集合名（十张表共用一对端点，见 `breeze-server/README.md`）。
abstract final class ServerCollections {
  const ServerCollections._();

  static const String favorites = 'favorites';
  static const String histories = 'histories';
  static const String folders = 'folders';
  static const String links = 'links';
  static const String follows = 'follows';
  static const String readPreferences = 'read-preferences';
  static const String readChapters = 'read-chapters';
  static const String searchBookmarks = 'search-bookmarks';
  static const String searchSubscriptions = 'search-subscriptions';
  static const String settings = 'settings';
}

/// 服务端插件元数据（`GET /api/v1/plugins` 的 `items[]`，不含脚本正文）。
class ServerPluginInfo {
  const ServerPluginInfo({
    required this.id,
    required this.uuid,
    required this.name,
    required this.version,
    required this.isEnabled,
    required this.isDeleted,
    required this.debug,
    required this.debugUrl,
    required this.sortOrder,
    required this.insertedAtMs,
    required this.updatedAtMs,
    required this.lastLoadSuccess,
    required this.lastLoadError,
    required this.info,
    required this.scriptRevision,
    required this.scriptUpdatedAtMs,
    required this.hasScript,
  });

  final int id;
  final String uuid;
  final String name;
  final String version;
  final bool isEnabled;
  final bool isDeleted;
  final bool debug;
  final String? debugUrl;
  final int? sortOrder;
  final int insertedAtMs;
  final int updatedAtMs;
  final bool lastLoadSuccess;
  final String? lastLoadError;

  /// 插件 `getInfo` 返回的原始 JSON。
  final Map<String, dynamic> info;
  final String scriptRevision;
  final int scriptUpdatedAtMs;
  final bool hasScript;

  String get infoJson => jsonEncode(info);

  factory ServerPluginInfo.fromJson(Map<String, dynamic> json) {
    final info = json['info'];
    return ServerPluginInfo(
      id: _int(json['id']),
      uuid: _string(json['uuid']),
      name: _string(json['name']),
      version: _string(json['version']),
      isEnabled: _bool(json['isEnabled']),
      isDeleted: _bool(json['isDeleted']),
      debug: _bool(json['debug']),
      debugUrl: json['debugUrl']?.toString(),
      sortOrder: json['sortOrder'] == null ? null : _int(json['sortOrder']),
      insertedAtMs: _int(json['insertedAt']),
      updatedAtMs: _int(json['updatedAt']),
      lastLoadSuccess: _bool(json['lastLoadSuccess']),
      lastLoadError: json['lastLoadError']?.toString(),
      info: info is Map ? Map<String, dynamic>.from(info) : const {},
      scriptRevision: _string(json['scriptRevision']),
      scriptUpdatedAtMs: _int(json['scriptUpdatedAt']),
      hasScript: _bool(json['hasScript']),
    );
  }
}

/// 插件调用结果。
///
/// JSON 返回值时 [bytes] 是 `data` 的 UTF-8 JSON 编码（与 FRB 的
/// `QjsCallResult.bytes` 语义一致）；二进制返回值时是原始字节。
class ServerPluginCallResult {
  const ServerPluginCallResult({required this.source, required this.bytes});

  final String source;
  final Uint8List bytes;
}

/// 把插件的 `argsJson` 解析成请求体里的 `args` 字段。
///
/// 解析失败时退化成空对象：服务端只关心结构，坏 JSON 交给插件侧报错。
Object? decodePluginArgs(String argsJson) {
  final text = argsJson.trim();
  if (text.isEmpty) return const <String, dynamic>{};
  try {
    return jsonDecode(text);
  } catch (_) {
    return const <String, dynamic>{};
  }
}

/// 服务端代抓一次远端资源的结果（`POST /api/v1/plugins/fetch-url`）。
///
/// `.br` 资源已由服务端解压（[brotliDecoded] 为 true），客户端不要重复解压。
class ServerPluginFetchResult {
  const ServerPluginFetchResult({
    required this.url,
    required this.status,
    required this.ok,
    required this.contentType,
    required this.contentEncoding,
    required this.brotliDecoded,
    required this.text,
    required this.headers,
  });

  /// 实际命中的候选地址。
  final String url;
  final int status;
  final bool ok;
  final String contentType;
  final String contentEncoding;

  /// 正文是否已被服务端按 brotli 解压。
  final bool brotliDecoded;
  final String text;

  /// 关键响应头（`content-type` 以及限流相关的几个）。
  final Map<String, String> headers;

  /// 正文的 UTF-8 字节（[FetchResponse.body] 语义）。
  Uint8List get bytes => Uint8List.fromList(utf8.encode(text));

  factory ServerPluginFetchResult.fromJson(Map<String, dynamic> json) {
    final headers = <String, String>{};
    final rawHeaders = json['headers'];
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        final value = entry.value?.toString() ?? '';
        if (value.isNotEmpty) {
          headers[entry.key.toString().toLowerCase()] = value;
        }
      }
    }
    final contentType = _string(json['contentType']);
    if (contentType.isNotEmpty) {
      headers.putIfAbsent('content-type', () => contentType);
    }
    final contentEncoding = _string(json['contentEncoding']);
    if (contentEncoding.isNotEmpty) {
      headers.putIfAbsent('content-encoding', () => contentEncoding);
    }
    return ServerPluginFetchResult(
      url: _string(json['url']),
      status: _int(json['status']),
      ok: _bool(json['ok']),
      contentType: contentType,
      contentEncoding: contentEncoding,
      brotliDecoded: _bool(json['brotliDecoded']),
      text: _string(json['text']),
      headers: headers,
    );
  }
}

/// 服务端抓到的云端插件列表（`GET /api/v1/plugins/cloud-list`）。
class ServerCloudPluginList {
  const ServerCloudPluginList({required this.url, required this.payload});

  /// 命中的通道地址（便于日志里定位是哪一条镜像生效）。
  final String url;

  /// 列表 JSON 原文。
  final String payload;

  factory ServerCloudPluginList.fromJson(Map<String, dynamic> json) {
    return ServerCloudPluginList(
      url: _string(json['url']),
      payload: _string(json['payload']),
    );
  }
}

/// 插件更新通道的远端版本（`POST /api/v1/plugins/check-update`）。
class ServerPluginUpdateCheck {
  const ServerPluginUpdateCheck({
    required this.version,
    required this.channel,
    required this.url,
  });

  final String version;

  /// `npm` / `updateUrl`。
  final String channel;
  final String url;

  factory ServerPluginUpdateCheck.fromJson(Map<String, dynamic> json) {
    return ServerPluginUpdateCheck(
      version: _string(json['version']),
      channel: _string(json['channel']),
      url: _string(json['url']),
    );
  }
}

/// 服务端存储占用（`GET /api/v1/storage/stats`）。
class ServerStorageStats {
  const ServerStorageStats({
    this.cacheBytes = 0,
    this.downloadsBytes = 0,
    this.databaseBytes = 0,
    this.totalBytes = 0,
  });

  /// 缓存 / 临时文件占用。
  final int cacheBytes;

  /// 下载资产占用。
  final int downloadsBytes;

  /// SQLite 数据库（含 WAL / SHM）占用。
  final int databaseBytes;

  /// 三项之和。
  final int totalBytes;

  factory ServerStorageStats.fromJson(Map<String, dynamic> json) {
    return ServerStorageStats(
      cacheBytes: _int(json['cacheBytes']),
      downloadsBytes: _int(json['downloadsBytes']),
      databaseBytes: _int(json['databaseBytes']),
      totalBytes: _int(json['totalBytes']),
    );
  }
}

/// 服务端缓存清理结果（`POST /api/v1/storage/clear-cache`）。
class ServerCacheClearResult {
  const ServerCacheClearResult({
    this.clearedBytes = 0,
    this.remainingCacheBytes = 0,
  });

  /// 本次释放的字节数。
  final int clearedBytes;

  /// 清理后缓存目录的剩余占用（文件被占用时会大于 0）。
  final int remainingCacheBytes;

  factory ServerCacheClearResult.fromJson(Map<String, dynamic> json) {
    return ServerCacheClearResult(
      clearedBytes: _int(json['clearedBytes']),
      remainingCacheBytes: _int(json['remainingCacheBytes']),
    );
  }
}

String _string(Object? value) => value?.toString() ?? '';

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _bool(Object? value) {
  if (value is bool) return value;
  final text = value?.toString().toLowerCase();
  return text == 'true' || text == '1';
}
