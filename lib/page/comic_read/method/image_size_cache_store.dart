/// 阅读器图片尺寸缓存（按平台选择实现）。
///
/// - 原生：`image_size_cache_store_io.dart`，zstd 压缩后落盘，页面重开可秒回尺寸；
/// - Web：`image_size_cache_store_web.dart`，没有 `dart:io` / FRB，退化为内存内空表。
library;

export 'package:zephyr/page/comic_read/method/image_size_cache_store_io.dart'
    if (dart.library.js_interop) 'package:zephyr/page/comic_read/method/image_size_cache_store_web.dart';
