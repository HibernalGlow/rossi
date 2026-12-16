import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

Future<void> manageCacheSize(WidgetRef ref) async {
  // 浏览器没有可枚举的本地缓存目录（`path_provider` 在 Web 上会抛
  // MissingPluginException），自动清理整体跳过。
  if (isWeb) return;
  final settingNotifier = ref.read(globalSettingNotifierProvider.notifier);
  final currentState = settingNotifier.currentState;

  if (!currentState.cacheSetting.autoCleanCache) {
    logger.d('Auto clean cache disabled, skipping.');
    return;
  }

  final String cachePath = await getCachePath();
  int totalSize = 0;

  try {
    final directory = Directory(cachePath);
    if (!await directory.exists()) return;

    final List<FileSystemEntity> entities = directory.listSync(recursive: true);

    for (var entity in entities) {
      final bool isSentryFile = entity.path
          .split(BreezePlatform.pathSeparator)
          .contains('sentry');

      if (entity is File && !isSentryFile) {
        try {
          totalSize += await entity.length();
        } on FileSystemException {
          continue;
        }
      }
    }
  } catch (e) {
    logger.e('Error calculating cache size: $e');
  }

  final maxSize = currentState.cacheSetting.cacheSizeLimit;
  if (totalSize >= maxSize) {
    logger.d(
      'Cache size exceeded ${maxSize / (1024 * 1024)} MB, clearing cache...',
    );
    settingNotifier.updateState(
      (current) => current.copyWith(needCleanCache: true),
    );
  } else {
    logger.d(
      'Current cache size (excluding Sentry): ${totalSize / (1024 * 1024)} MB',
    );
    settingNotifier.updateState(
      (current) => current.copyWith(needCleanCache: false),
    );
  }
}

Future<void> clearCache(String cachePath) async {
  // 浏览器没有本地缓存目录，缓存由 HTTP 层与 Service Worker 自行管理。
  if (isWeb) return;
  try {
    final directory = Directory(cachePath);
    if (!await directory.exists()) return;

    // 2. 清理时不能直接 delete(recursive: true)，否则 sentry 文件夹也会被删
    // 我们需要遍历并删除非 sentry 的内容
    final List<FileSystemEntity> entities = directory.listSync(
      recursive: false,
    );

    for (var entity in entities) {
      final String name = entity.path.split(BreezePlatform.pathSeparator).last;
      if (name != 'sentry') {
        // 删除文件或文件夹（递归）
        await entity.delete(recursive: true);
      }
    }
    logger.d('Cache cleared successfully (Sentry folder preserved).');
  } catch (e) {
    logger.e('Error clearing cache: $e');
  }
}
