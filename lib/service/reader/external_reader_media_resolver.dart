import 'dart:io';
import 'dart:typed_data';

import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

/// 外部来源取图结果。
final class ExternalMediaResolution {
  const ExternalMediaResolution({
    required this.isExternal,
    this.localPath,
    this.isMissing = false,
    this.fetchBytes,
  });

  /// 该来源是否已被登记为外部来源（决定是否绕开插件运行时）。
  final bool isExternal;

  /// 命中本地缓存文件时的绝对路径。
  final String? localPath;

  /// 外部来源确实无图（空 URL 或占位 URL），调用方应直接返回哨兵值。
  final bool isMissing;

  /// 带外部来源 headers 直连取图。
  final Future<Uint8List> Function()? fetchBytes;
}

/// 外部来源（Ptilo 等）图片的取图分支。
///
/// 从 `picture.dart` 抽出，原因有两条：
/// 1. `picture.dart` 已逼近单文件 1000 行上限（AGENTS.md 红线）；
/// 2. 外部来源的取图规则与插件运行时完全不同 —— 它不走 QuickJS 插件、
///    不做 JM 混淆解码，只认「本地解析器优先，其次带 headers 直连」。
///
/// 返回值语义与 `getCachePicture` 保持一致：
/// - 命中本地文件时返回绝对路径；
/// - 需要调用方继续走通用下载时返回 `null`；
/// - 明确无图时返回 `'404'` 哨兵值。
final class ExternalReaderMediaResolver {
  const ExternalReaderMediaResolver._();

  /// 一次性判定来源类型、尝试本地解析、并识别无图哨兵。
  static Future<ExternalMediaResolution> resolve({
    required String url,
    required String source,
    required String comicId,
    void Function(String path)? onLocalPath,
  }) async {
    if (!isExternal(source, comicId)) {
      return const ExternalMediaResolution(isExternal: false);
    }
    final localPath = await tryResolveLocal(
      url: url,
      source: source,
      comicId: comicId,
    );
    if (localPath != null) {
      onLocalPath?.call(localPath);
      return ExternalMediaResolution(isExternal: true, localPath: localPath);
    }
    return ExternalMediaResolution(
      isExternal: true,
      isMissing: isPlaceholder(url, source),
      fetchBytes: () => fetchBytes(url: url, source: source, comicId: comicId),
    );
  }

  /// 尝试用外部来源规则解析这张图。
  ///
  /// [onLocalPath] 在命中本地文件后回调，供调用方接管超分等副作用。
  static Future<String?> tryResolveLocal({
    required String url,
    required String source,
    required String comicId,
  }) async {
    final entry = ExternalReaderMediaRegistry.instance.lookup(source, comicId);
    final resolver = entry?.imageFileResolver;
    if (resolver == null || url.trim().isEmpty) return null;
    final resolved = await resolver(url);
    if (resolved == null || resolved.isEmpty) return null;
    final file = File(resolved);
    if (!await file.exists() || await file.length() == 0) return null;
    return resolved;
  }

  /// 仅查本地缓存的缩略图解析：优先走来源侧提供的纯缓存 [thumbnailFileResolver]，
  /// 避免在等待原图期间发 RPC 或重新下载缩略图；旧调用方未提供时才回退 [tryResolveLocal]。
  static Future<String?> tryResolveCachedThumbnail({
    required String url,
    required String source,
    required String comicId,
  }) async {
    final entry = ExternalReaderMediaRegistry.instance.lookup(source, comicId);
    if (entry == null) return null;
    final thumbResolver = entry.thumbnailFileResolver;
    if (thumbResolver != null) {
      final resolved = await thumbResolver(url);
      if (resolved == null || resolved.isEmpty) return null;
      final file = File(resolved);
      if (!await file.exists() || await file.length() == 0) return null;
      return resolved;
    }
    return tryResolveLocal(url: url, source: source, comicId: comicId);
  }

  /// 该来源是否已被登记为外部来源（决定是否绕开插件运行时）。
  static bool isExternal(String source, String comicId) {
    return ExternalReaderMediaRegistry.instance.lookup(source, comicId) !=
            null ||
        ExternalReaderMediaRegistry.instance.isExternalSource(source);
  }

  /// 无图哨兵：外部来源的空 URL 或占位 URL 不该继续走网络。
  static bool isPlaceholder(String url, String source) {
    return url.trim().isEmpty || url.startsWith('$source-placeholder://');
  }

  /// 带外部来源 headers 直连取图。
  static Future<Uint8List> fetchBytes({
    required String url,
    required String source,
    required String comicId,
    Map<String, String> fallbackHeaders = const {},
  }) async {
    final entry = ExternalReaderMediaRegistry.instance.lookup(source, comicId);
    final scopedHeaders = entry?.mediaHeadersResolver == null
        ? entry?.headers ?? fallbackHeaders
        : await entry!.resolveHeadersFor(url);
    final response = await fetch(
      url,
      headers: {'User-Agent': 'Breeze/1.0', ...scopedHeaders},
    );
    return response.body;
  }
}
