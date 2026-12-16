/// 原生：图片来自本地文件。
library;

import 'dart:io';

import 'package:flutter/widgets.dart';

/// 把图片路径转成 [ImageProvider]；空路径返回 null。
///
/// 原生平台的图片都由本地缓存/下载目录给出，统一走 [FileImage]；
/// 若路径本身是 HTTP URL（服务端资产直链），改用 [NetworkImage]。
ImageProvider? localImageProvider(String? source) {
  final path = source?.trim() ?? '';
  if (path.isEmpty) return null;
  if (path.startsWith('http://') || path.startsWith('https://')) {
    return NetworkImage(path);
  }
  return FileImage(File(path));
}
