import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as file_path;
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/network/http/plugin/qjs_image_runtime.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/reader_activity_gate.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/src/rust/decode/decode.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/util/storage/get_path.dart';

export 'package:zephyr/service/download/download_asset_store.dart'
    show normalizeStoredAssetPath;

const _kQjsRuntimeCancelled = '__QJS_RUNTIME_CANCELLED__';
const _kDownloadTaskCancelled = '__DOWNLOAD_TASK_CANCELLED__';
const _kJmPluginUuid = 'bf99008d-010b-4f17-ac7c-61a9b57dc3d9';

void _throwIfDownloadCancelled(String taskGroupKey) {
  if (taskGroupKey.isNotEmpty && isDownloadCancelSignaled(taskGroupKey)) {
    throw const DownloadTaskCancelledException();
  }
}

const _kJmCheckFnPath = 'isJm';

/// 插件是否需要 JM 反混淆的记忆缓存：key 为归一化后的插件 id（调试运行时会带上 runtime 名）。
///
/// 首次命中时调用插件 `isJm` 探测并记忆结果，避免每张图都走一次 QJS 调用；
/// 探测抛错与返回 false 都记为 false（插件未实现该函数时抛错是常态）。
final Map<String, bool> _jmPluginDeobfuscationCache = <String, bool>{};
final Map<String, Future<bool>> _jmPluginDeobfuscationInflight =
    <String, Future<bool>>{};

/// 是否对该插件的图片做 JM 反混淆：`(uuid 命中 || 插件 isJm 返回 true) && page`。
Future<bool> _shouldApplyJmDeobfuscation({
  required String pluginId,
  String? runtimeName,
  required PictureType pictureType,
  bool probePlugin = true,
}) async {
  if (pictureType != PictureType.page) return false;
  if (pluginId == _kJmPluginUuid) return true;
  if (!probePlugin) return false;
  final trimmedRuntime = runtimeName?.trim() ?? '';
  final cacheKey = trimmedRuntime.isEmpty || trimmedRuntime == pluginId
      ? pluginId
      : '$pluginId::$trimmedRuntime';
  final cached = _jmPluginDeobfuscationCache[cacheKey];
  if (cached != null) return cached;
  final inflight = _jmPluginDeobfuscationInflight[cacheKey];
  if (inflight != null) return inflight;
  final future = _queryPluginIsJm(
    pluginId,
    trimmedRuntime.isEmpty ? null : trimmedRuntime,
  );
  _jmPluginDeobfuscationInflight[cacheKey] = future;
  final isJm = await future;
  logger.d(isJm);
  _jmPluginDeobfuscationInflight.remove(cacheKey);
  _jmPluginDeobfuscationCache[cacheKey] = isJm;
  return isJm;
}

/// 调用插件 `isJm` 函数；任何错误都吞掉并视为 false。
Future<bool> _queryPluginIsJm(String pluginId, String? runtimeName) async {
  try {
    final result = await executeQjsCall(
      pluginId: pluginId,
      runtimeName: runtimeName,
      fnPath: _kJmCheckFnPath,
      argsJson: '{}',
    );
    return _parseIsJmResult(
      jsonDecode(utf8.decode(result.bytes, allowMalformed: true)),
    );
  } catch (_) {
    return false;
  }
}

/// 插件 `isJm` 只返回裸 `bool`；其他形状一律视为 false。
bool _parseIsJmResult(Object? decoded) {
  return decoded == true;
}

/// Web 图片地址：优先走 `breeze-server` 的插件图片代理，其次退回原始 URL。
///
/// 代理端点由服务端执行插件取图（带 Referer/UA 等插件内设置的请求头，并按需
/// 做禁漫反混淆），浏览器只负责按 URL 渲染，不需要 `dart:io` 或本地字节日志。
String _webPictureSource({required String from, required String url}) {
  final trimmedUrl = url.trim();
  final session = ServerSession.instance;
  if (session.isConnected) {
    final proxy = session.requireClient.buildPluginImageProxyUrl(
      uuid: from,
      url: trimmedUrl,
    );
    if (proxy.isNotEmpty) return proxy;
  }
  return trimmedUrl;
}

Future<String> getCachePicture({
  required String from,
  String url = '',
  String path = '',
  String cartoonId = '1',
  String chapterId = '',
  String storageChapterId = '',
  PictureType pictureType = PictureType.page,
  Map<String, dynamic>? extern,
  int index = 0,
  bool applyRealSr = true,
  bool usePlugin = true,
}) async {
  final resolvedFrom = normalizePluginId(from);
  if (resolvedFrom.isEmpty) {
    throw StateError('getCachePicture missing pluginId');
  }
  if (url.contains("nopic-Male.gif")) return "nopic-Male.gif";

  final directPath = path.trim();
  if (directPath.isEmpty) {
    return '404';
  }

  // Web：浏览器没有本地文件系统，也没有本地 QJS / FRB 解码能力。图片统一交给
  // `breeze-server` 的插件图片代理端点（服务端执行插件、带请求头、按需反混淆），
  // 这里只返回 HTTP URL，由 `NetworkImage` 直接渲染（见 `util/io/local_image.dart`）。
  if (isWeb) {
    return _webPictureSource(from: resolvedFrom, url: url);
  }

  final assetStore = DownloadAssetStore(
    from: resolvedFrom,
    path: directPath,
    cartoonId: cartoonId,
    chapterId: chapterId,
    storageChapterId: storageChapterId,
    pictureType: pictureType,
  );
  final existingDownload = await assetStore.findExistingDownload();

  if (existingDownload != null) {
    try {
      // 超分 + WebP 转换统一封装，内部会判断分辨率并保留原文件名。
      if (pictureType == PictureType.page && applyRealSr) {
        await RealSrSuperResolution.upscaleAndConvertToWebp(
          existingDownload.path,
        );
      }
      return existingDownload.path;
    } catch (e) {
      logger.w(
        'getCachePicture: 已存在下载文件不可访问，准备继续查找新缓存/网络: ${existingDownload.path}',
        error: e,
      );
    }
  }

  final existingCache = await assetStore.findCanonicalCache();
  if (existingCache != null) {
    try {
      if (pictureType == PictureType.page && applyRealSr) {
        await RealSrSuperResolution.upscaleAndConvertToWebp(existingCache.path);
      }
      return existingCache.path;
    } catch (e) {
      logger.w(
        'getCachePicture: 缓存文件存在但无法访问，删除并重新下载: ${existingCache.path}',
        error: e,
      );
      try {
        await File(existingCache.path).delete();
      } catch (deleteError) {
        logger.e(
          'getCachePicture: 删除损坏缓存文件失败: ${existingCache.path}',
          error: deleteError,
        );
      }
    }
  }

  final newCacheFilePath = await assetStore.canonicalCachePath();

  // 3) 服务端已下载的资产：直接取字节写入本地 canonical 缓存。
  //
  // 服务端落盘前已经做过禁漫反混淆，这里不需要再走 decodeAndSaveImage，
  // 也不依赖插件运行时（插件未安装 / 已禁用时仍可读服务端下载）。
  final serverAssetBytes = await DownloadServiceManager.instance
      .fetchServerAsset(
        source: resolvedFrom,
        comicId: cartoonId,
        path: directPath,
        chapterId: chapterId,
        storageChapterId: storageChapterId,
      );
  if (serverAssetBytes != null && serverAssetBytes.isNotEmpty) {
    try {
      await saveImage(serverAssetBytes, newCacheFilePath);
      if (pictureType == PictureType.page && applyRealSr) {
        await RealSrSuperResolution.upscaleAndConvertToWebp(newCacheFilePath);
      }
      return newCacheFilePath;
    } catch (e, s) {
      logger.w(
        'getCachePicture: 服务端图片写入缓存失败，回退在线下载: $newCacheFilePath',
        error: e,
        stackTrace: s,
      );
    }
  }

  if (url.isEmpty) {
    throw Exception('404');
  }

  extern = {...?extern};
  extern['priority'] ??= 0;

  final Uint8List imageData;
  if (usePlugin) {
    imageData = await downloadImageWithRetry(
      url,
      source: resolvedFrom,
      extern: extern,
    );
  } else {
    // 插件图标在未安装或禁用插件时也需要加载，不依赖插件运行时。
    try {
      final response = await fetch(
        url,
        headers: const {'User-Agent': 'Breeze/1.0'},
      );
      imageData = response.body;
    } on FetchException catch (e) {
      throw DownloadPictureHttpException(
        url,
        e.statusText,
        statusCode: e.status,
        responseBodyLength: e.response.body.length,
      );
    }
  }

  final shouldDeobfuscateCache = await _shouldApplyJmDeobfuscation(
    pluginId: resolvedFrom,
    pictureType: pictureType,
    probePlugin: usePlugin,
  );
  if (shouldDeobfuscateCache) {
    await decodeAndSaveImage(
      imageData,
      chapterId.let(toInt),
      newCacheFilePath,
      url,
    );
    // 验证文件已成功保存
    if (await File(newCacheFilePath).exists()) {
      if (pictureType == PictureType.page && applyRealSr) {
        await RealSrSuperResolution.upscaleAndConvertToWebp(newCacheFilePath);
      }
      return newCacheFilePath;
    } else {
      throw Exception('图片保存失败');
    }
  }

  // 保存图片
  await saveImage(imageData, newCacheFilePath);

  // 验证文件已成功保存
  if (await File(newCacheFilePath).exists() &&
      await File(newCacheFilePath).length() > 0) {
    // 超分 + WebP 转换统一封装，内部会判断分辨率并保留原文件名
    if (pictureType == PictureType.page && applyRealSr) {
      await RealSrSuperResolution.upscaleAndConvertToWebp(newCacheFilePath);
    }
    return newCacheFilePath;
  } else {
    throw Exception('图片保存失败');
  }
}

/// 在不触发下载的前提下，解析图片已存在的本地路径。
///
/// 查找顺序与 [getCachePicture] 的缓存命中分支一致：
/// 新下载路径 → 高概率旧下载路径 → 新缓存路径。
/// 找不到时返回空字符串。用于阅读器预解析图片尺寸等只需要本地文件的场景。
Future<String> findCachedPicturePath({
  required String from,
  String path = '',
  String cartoonId = '1',
  String chapterId = '',
  String storageChapterId = '',
  PictureType pictureType = PictureType.page,
}) async {
  final resolvedFrom = normalizePluginId(from);
  if (resolvedFrom.isEmpty) {
    return '';
  }

  final directPath = path.trim();
  if (directPath.isEmpty) {
    return '';
  }
  final existing = await DownloadAssetStore(
    from: resolvedFrom,
    path: directPath,
    cartoonId: cartoonId,
    chapterId: chapterId,
    storageChapterId: storageChapterId,
    pictureType: pictureType,
  ).findExisting();
  if (existing == null) return '';
  return existing.path;
}

Future<String> downloadPicture({
  required String from,
  String url = '',
  String path = '',
  String cartoonId = '1',
  String chapterId = '',
  String storageChapterId = '',
  PictureType pictureType = PictureType.page,
  String? qjsName,
  String qjsTaskGroupKey = '',
  bool retry = false,
  bool Function()? shouldRetryUntilSuccess,
  Map<String, dynamic> extern = const <String, dynamic>{},
  bool applyRealSr = true,
}) async {
  final result = await downloadPictureResult(
    from: from,
    url: url,
    path: path,
    cartoonId: cartoonId,
    chapterId: chapterId,
    storageChapterId: storageChapterId,
    pictureType: pictureType,
    qjsName: qjsName,
    qjsTaskGroupKey: qjsTaskGroupKey,
    retry: retry,
    shouldRetryUntilSuccess: shouldRetryUntilSuccess,
    applyRealSr: applyRealSr,
    extern: extern,
  );
  if (result.status == DownloadPictureResultStatus.notFound ||
      result.status == DownloadPictureResultStatus.emptyData ||
      result.status == DownloadPictureResultStatus.failed) {
    return '404';
  }
  return result.path;
}

Future<DownloadPictureResult> downloadPictureResult({
  required String from,
  String url = '',
  String path = '',
  String cartoonId = '1',
  String chapterId = '',
  String storageChapterId = '',
  PictureType pictureType = PictureType.page,
  String? qjsName,
  String qjsTaskGroupKey = '',
  bool retry = false,
  bool Function()? shouldRetryUntilSuccess,
  Map<String, dynamic> extern = const <String, dynamic>{},
  bool applyRealSr = true,
}) async {
  final resolvedFrom = normalizePluginId(from);
  if (resolvedFrom.isEmpty) {
    throw StateError('downloadPicture missing pluginId');
  }
  if (url.isEmpty) {
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.notFound,
      error: StateError('图片 URL 为空'),
      errorStackTrace: StackTrace.current,
    );
  }

  // 不能通过 URL 文本判断资源是否不存在，合法文件名也可能包含 404，
  // 例如 00404.webp。真正的 HTTP 404/422 在请求结果中按状态码处理。
  if (path.trim().isEmpty) {
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.notFound,
      error: StateError('图片保存路径为空'),
      errorStackTrace: StackTrace.current,
    );
  }

  final assetStore = DownloadAssetStore(
    from: resolvedFrom,
    path: path,
    cartoonId: cartoonId,
    chapterId: chapterId,
    storageChapterId: storageChapterId,
    pictureType: pictureType,
  );
  final existingDownload = await assetStore.findCanonicalDownload();
  if (existingDownload != null) {
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.existing,
      path: existingDownload.path,
      location: DownloadAssetLocation.canonicalDownload,
    );
  }

  // 下载时缓存只检查新的 canonical 路径，不兼容旧缓存。
  final existingCache = await assetStore.findCanonicalCache();
  if (existingCache != null) {
    try {
      final canonicalDownloadPath = await assetStore.canonicalDownloadPath();
      await assetStore.copyFileAtomically(
        sourcePath: existingCache.path,
        finalPath: canonicalDownloadPath,
        taskId: qjsTaskGroupKey,
      );
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.downloaded,
        path: canonicalDownloadPath,
        location: DownloadAssetLocation.canonicalDownload,
      );
    } catch (e) {
      logger.w(
        'downloadPicture: 新缓存不可复制，准备重新下载: ${existingCache.path}',
        error: e,
      );
      try {
        await File(existingCache.path).delete();
      } catch (deleteError) {
        logger.e(
          'downloadPicture: 删除不可复用缓存失败: ${existingCache.path}',
          error: deleteError,
        );
      }
    }
  }

  // 新下载路径和新缓存路径都没有命中后，才兼容查找旧下载布局。
  final legacyDownload = await assetStore.findLegacyDownload();
  if (legacyDownload != null) {
    try {
      final canonicalDownloadPath = await assetStore.migrateDownload(
        legacyDownload,
      );
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.existing,
        path: canonicalDownloadPath,
        location: DownloadAssetLocation.canonicalDownload,
      );
    } catch (e) {
      logger.w(
        'downloadPicture: 旧下载文件不可迁移，准备重新下载: ${legacyDownload.path}',
        error: e,
      );
    }
  }

  Uint8List imageData;
  try {
    imageData = await downloadImageWithRetry(
      url,
      source: resolvedFrom,
      retry: retry,
      shouldRetryUntilSuccess: shouldRetryUntilSuccess,
      qjsName: qjsName,
      qjsTaskGroupKey: qjsTaskGroupKey,
      extern: extern,
      maxRetries: 10,
    );
  } catch (e, stackTrace) {
    if (_isDownloadTaskCancelledError(e) || _isQjsRuntimeCancelledError(e)) {
      rethrow;
    }
    if (e is DownloadPictureNotFoundException) {
      logger.w('下载图片资源不存在: source=$resolvedFrom url=$url');
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.notFound,
        error: e,
        errorStackTrace: stackTrace,
      );
    }
    if (e is DownloadPictureEmptyDataException) {
      logger.w('下载图片返回空数据: source=$resolvedFrom url=$url');
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.emptyData,
        error: e,
        errorStackTrace: stackTrace,
      );
    }
    logger.w('downloadPicture failed source=$resolvedFrom url=$url', error: e);
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.failed,
      error: e,
      errorStackTrace: stackTrace,
    );
  }

  _throwIfDownloadCancelled(qjsTaskGroupKey);

  final downloadFilePath = await assetStore.canonicalDownloadPath();

  try {
    final shouldDeobfuscateDownload = await _shouldApplyJmDeobfuscation(
      pluginId: resolvedFrom,
      runtimeName: qjsName,
      pictureType: pictureType,
    );
    if (shouldDeobfuscateDownload) {
      await decodeAndSaveImage(
        imageData,
        chapterId.let(toInt),
        downloadFilePath,
        url,
        taskId: qjsTaskGroupKey,
      );
    } else {
      await saveImage(imageData, downloadFilePath, taskId: qjsTaskGroupKey);
    }
  } catch (e, stackTrace) {
    if (_isDownloadTaskCancelledError(e) || _isQjsRuntimeCancelledError(e)) {
      rethrow;
    }
    logger.w(
      'downloadPicture save failed source=$resolvedFrom url=$url',
      error: e,
    );
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.failed,
      error: e,
      errorStackTrace: stackTrace,
    );
  }

  _throwIfDownloadCancelled(qjsTaskGroupKey);
  final finalFile = File(downloadFilePath);
  if (!await finalFile.exists()) {
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.failed,
      error: StateError('图片保存后文件不存在: $downloadFilePath'),
      errorStackTrace: StackTrace.current,
    );
  }
  if (await finalFile.length() <= 0) {
    return DownloadPictureResult(
      status: DownloadPictureResultStatus.failed,
      error: StateError('图片保存后文件为空: $downloadFilePath'),
      errorStackTrace: StackTrace.current,
    );
  }
  // 导出等只读场景传 applyRealSr=false，避免改动已落盘文件。
  // 阅读页活跃时暂停后台下载侧自动超分，防止 GPU/CPU 争抢导致滑动掉帧；
  // 后续阅读该页时 getCachePicture 仍会按需补做超分。
  if (pictureType == PictureType.page &&
      applyRealSr &&
      !ReaderActivityGate.instance.isReaderActive) {
    await RealSrSuperResolution.upscaleAndConvertToWebp(downloadFilePath);
  }
  return DownloadPictureResult(
    status: DownloadPictureResultStatus.downloaded,
    path: downloadFilePath,
    location: DownloadAssetLocation.canonicalDownload,
  );
}

/// 删除漫画下载根目录。
///
/// 新布局按 hash(from)/hash(cartoonId) 组织；同时清理已知的旧布局根目录。
Future<void> deleteComicDownloadDirectory(
  String from,
  String comicId, {
  String? legacyStorageRoot,
}) async {
  final legacyRoot = legacyStorageRoot?.trim() ?? '';
  if (legacyRoot.isNotEmpty && file_path.isAbsolute(legacyRoot)) {
    try {
      final legacyDirectory = Directory(legacyRoot);
      if (legacyDirectory.existsSync()) {
        legacyDirectory.deleteSync(recursive: true);
      }
    } catch (e) {
      logger.w('同步删除历史下载目录失败: $legacyRoot', error: e);
    }
  }

  final downloadRoot = await getDownloadPath();
  String? canonicalRoot;
  try {
    canonicalRoot = file_path.join(
      downloadRoot,
      encodePath(path: normalizePluginId(from)),
      encodePath(path: comicId.trim()),
    );
  } catch (e) {
    logger.d('生成新下载目录失败，继续清理旧目录: $comicId, error=$e');
  }
  final legacyEncodedRoot = await _buildComicDownloadRoot(
    from,
    comicId,
    encoded: true,
  );
  final legacyRawRoot = await _buildComicDownloadRoot(
    from,
    comicId,
    encoded: false,
  );

  if (canonicalRoot != null &&
      DownloadAssetStore.isWithinRoot(downloadRoot, canonicalRoot)) {
    await _tryDeleteDirectory(canonicalRoot);
  }
  if (DownloadAssetStore.isWithinRoot(downloadRoot, legacyEncodedRoot)) {
    await _tryDeleteDirectory(legacyEncodedRoot);
  }
  if (DownloadAssetStore.isWithinRoot(downloadRoot, legacyRawRoot)) {
    await _tryDeleteDirectory(legacyRawRoot);
  } else {
    logger.w('跳过越界的历史下载目录删除: $legacyRawRoot');
  }

  // 旧记录可能保存了当前平台之外的绝对 storageRoot。正常读取不依赖它；
  // 删除下载记录时，如果调用方明确传入且该目录仍存在，则兼容清理这个
  // 历史目录，避免旧版本导入的数据留下孤立文件。
}

Future<String> _buildComicDownloadRoot(
  String from,
  String comicId, {
  required bool encoded,
}) async {
  return file_path.join(
    await getDownloadPath(),
    normalizePluginId(from),
    'original',
    encoded ? encodePath(path: comicId.trim()) : comicId.trim(),
  );
}

Future<void> _tryDeleteDirectory(String path) async {
  final dir = Directory(path);
  if (await dir.exists()) {
    try {
      await dir.delete(recursive: true);
    } catch (e) {
      logger.w('删除目录失败: $path, error: $e');
    }
  }
}

Future<Uint8List> downloadImageWithRetry(
  String url, {
  required String source,
  bool retry = false,
  int maxRetries = 10,
  bool Function()? shouldRetryUntilSuccess,
  String? qjsName,
  String qjsTaskGroupKey = '',
  Map<String, dynamic> extern = const <String, dynamic>{},
}) async {
  var attempts = 0;
  while (true) {
    try {
      attempts += 1;
      _throwIfDownloadCancelled(qjsTaskGroupKey);
      final pluginId = source.trim();
      if (pluginId.isEmpty) {
        throw StateError('downloadImageWithRetry missing plugin id');
      }
      final runtimeName = qjsName?.trim().isNotEmpty == true
          ? qjsName!.trim()
          : pluginId;
      final args = <String, dynamic>{"url": url, "timeoutMs": 30000};
      if (qjsTaskGroupKey.isNotEmpty) {
        args["taskGroupKey"] = qjsTaskGroupKey;
      }
      final externPayload = <String, dynamic>{...extern};
      if (qjsTaskGroupKey.isNotEmpty) {
        externPayload["taskGroupKey"] = qjsTaskGroupKey;
      }
      if (externPayload.isNotEmpty) {
        args["extern"] = externPayload;
      }
      final result = await executeQjsFetchImageResult(
        pluginId: pluginId,
        runtimeName: runtimeName,
        fnPath: 'fetchImageBytes',
        argsJson: jsonEncode(args),
        taskGroupKey: qjsTaskGroupKey.isEmpty ? null : qjsTaskGroupKey,
      );

      if (result.error != null) {
        throw DownloadPictureHttpException(
          url,
          result.error!,
          statusCode: result.statusCode,
          responseBodyLength: result.responseBodyLength,
        );
      }

      final statusCode = result.statusCode;
      if (statusCode == 404 || statusCode == 422) {
        throw DownloadPictureNotFoundException(
          url,
          DownloadPictureHttpException(
            url,
            'HTTP $statusCode',
            statusCode: statusCode,
            responseBodyLength: result.responseBodyLength,
          ),
        );
      }
      if (statusCode != null && (statusCode < 200 || statusCode >= 300)) {
        throw DownloadPictureHttpException(
          url,
          'HTTP $statusCode',
          statusCode: statusCode,
          responseBodyLength: result.responseBodyLength,
        );
      }

      final bytes = result.bytes;
      if (bytes.isEmpty) {
        throw DownloadPictureEmptyDataException(url);
      }

      return bytes;
    } catch (e) {
      if (_isDownloadTaskCancelledError(e)) {
        throw const DownloadTaskCancelledException();
      }
      if (_isQjsRuntimeCancelledError(e)) {
        throw const DownloadTaskCancelledException();
      }
      if (e is DownloadPictureNotFoundException) {
        logger.w('下载图片资源不存在，跳过: $url');
        rethrow;
      }
      if (e is DownloadPictureEmptyDataException) {
        logger.w('下载图片返回空数据，停止重试: $url');
        rethrow;
      }
      if (e is DownloadPictureHttpException) {
        if (e.statusCode == 404 || e.statusCode == 422) {
          logger.w('下载图片资源不存在，跳过: $url');
          throw DownloadPictureNotFoundException(url, e);
        }
        logger.w(
          '图片请求失败，将按重试策略处理: $url '
          '(status=${e.statusCode}, bodyLength=${e.responseBodyLength})',
          error: e,
        );
      }
      logger.w('fetchImageBytes failed source=$source url=$url error=$e');

      if (e is TimeoutException) {
        logger.e('下载图片超时: $url, 准备重试...($attempts/$maxRetries)');
      } else {
        logger.e('下载图片失败: $e, URL: $url, 准备重试...($attempts/$maxRetries)');
      }

      final retryForever = shouldRetryUntilSuccess?.call() ?? false;
      if ((!retry && !retryForever) ||
          (!retryForever && attempts >= maxRetries)) {
        rethrow;
      }

      await _delayWithCancel(
        taskGroupKey: qjsTaskGroupKey,
        duration: const Duration(seconds: 1),
      );
    }
  }
}

bool _isQjsRuntimeCancelledError(Object error) {
  return error.toString().contains(_kQjsRuntimeCancelled);
}

bool _isDownloadTaskCancelledError(Object error) {
  return error.toString().contains(_kDownloadTaskCancelled) ||
      error.toString().contains(downloadTaskCancelledMessage);
}

enum DownloadPictureResultStatus {
  existing,
  downloaded,
  notFound,
  emptyData,
  failed,
}

class DownloadPictureResult {
  const DownloadPictureResult({
    required this.status,
    this.path = '',
    this.location,
    this.error,
    this.errorStackTrace,
  });

  final DownloadPictureResultStatus status;
  final String path;
  final DownloadAssetLocation? location;
  final Object? error;
  final StackTrace? errorStackTrace;

  bool get isSuccess =>
      status == DownloadPictureResultStatus.existing ||
      status == DownloadPictureResultStatus.downloaded;
}

class DownloadPictureNotFoundException implements Exception {
  const DownloadPictureNotFoundException(this.url, [this.cause]);

  final String url;
  final Object? cause;

  @override
  String toString() {
    final detail = cause?.toString().trim();
    if (detail == null || detail.isEmpty) {
      return '图片资源不存在: $url';
    }
    return '图片资源不存在: $url（$detail）';
  }
}

class DownloadPictureHttpException implements Exception {
  const DownloadPictureHttpException(
    this.url,
    this.message, {
    this.statusCode,
    this.responseBodyLength,
  });

  final String url;
  final String message;
  final int? statusCode;
  final int? responseBodyLength;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' HTTP $statusCode';
    final bodyLength = responseBodyLength?.toString() ?? '未知';
    return '图片请求失败$status (响应体 $bodyLength 字节): $url: $message';
  }
}

class DownloadPictureEmptyDataException implements Exception {
  const DownloadPictureEmptyDataException(this.url);

  final String url;

  @override
  String toString() => '图片下载返回空数据: $url';
}

Future<void> _delayWithCancel({
  required String taskGroupKey,
  required Duration duration,
}) async {
  if (taskGroupKey.isEmpty) {
    await Future.delayed(duration);
    return;
  }
  await raceWithDownloadCancel(taskGroupKey, Future<void>.delayed(duration));
}

Future<void> saveImage(
  Uint8List imageData,
  String filePath, {
  String taskId = '',
}) async {
  try {
    await DownloadAssetStore.writeBytesAtomically(
      imageData,
      finalPath: filePath,
      taskId: taskId,
    );
  } catch (e) {
    logger.e('保存图片失败: $filePath', error: e);
    rethrow;
  }
}

Future<void> ensureDirectoryExists(String filePath) async {
  await DownloadAssetStore.ensureParentDirectory(filePath);
}

Future<void> decodeAndSaveImage(
  Uint8List imgData,
  int chapterId,
  String fileName,
  String url, {
  String taskId = '',
}) async {
  if (imgData.isEmpty) {
    throw StateError('图片数据为空');
  }

  final temporaryPath = DownloadAssetStore.temporaryPathFor(
    fileName,
    taskId: taskId,
  );
  final imageInfo = ImageInfo(
    imgData: imgData,
    chapterId: chapterId,
    fileName: temporaryPath,
    url: url,
  );

  try {
    await antiObfuscationPicture(imageInfo: imageInfo);
    await DownloadAssetStore.commitTemporaryFile(temporaryPath, fileName);
  } catch (e, s) {
    logger.e(e, stackTrace: s);
    try {
      final temporaryFile = File(temporaryPath);
      if (await temporaryFile.exists()) await temporaryFile.delete();
    } catch (_) {}
    rethrow;
  }
}
