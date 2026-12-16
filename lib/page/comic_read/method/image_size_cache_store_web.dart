/// Web：阅读器图片尺寸缓存的内存占位实现。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器的页面尺寸缓存原本落在本地文件（需要 `dart:io` 与 FRB 的 zstd），
/// Web 瘦客户端没有这两样能力，因此这里退化成「永不命中、永不落盘」：
/// 阅读器仍然按真实图片解码结果更新内存缓存，只是刷新页面后不再恢复。
library;

import 'package:flutter/widgets.dart';

/// 阅读器图片尺寸缓存（Web 占位实现）。
class ImageSizeCacheStore {
  ImageSizeCacheStore({required this.sourceTag, required this.pageKeys});

  /// 数据来源标记（`from`），Web 上仅用于日志。
  final String sourceTag;

  /// 当前章节的页标识列表，Web 上仅用于日志。
  final List<String> pageKeys;

  /// Web 上没有可恢复的落盘缓存，恒返回空表。
  Future<Map<int, Size>> readIndexedSizes({
    required List<String> pageKeys,
    required int count,
  }) async => <int, Size>{};

  /// Web 上没有落盘位置，写入直接丢弃。
  Future<void> write({
    required List<String> pageKeys,
    required Map<int, Size> sizeCache,
    required Set<int> resolvedIndices,
    required int count,
  }) async {}

  /// 缓存文件路径；Web 上没有文件系统，返回空串。
  Future<String> cacheFilePath() async => '';

  /// 缓存统计；Web 上恒为 0。
  Future<({int recordCount, int fileBytes, String filePath})>
  getStats() async => (recordCount: 0, fileBytes: 0, filePath: '');
}
