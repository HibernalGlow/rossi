/// Web：图片只有 HTTP 来源。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器里没有本地文件路径，`picture.dart` 的 Web 分支已经把图片换成
/// `breeze-server` 的代理 URL，所以这里只处理 `http(s)`，其余一律返回 null，
/// 由调用方渲染占位图。
library;

import 'package:flutter/widgets.dart';

/// 把图片地址转成 [ImageProvider]；非 HTTP 地址返回 null。
ImageProvider? localImageProvider(String? source) {
  final path = source?.trim() ?? '';
  if (path.isEmpty) return null;
  if (path.startsWith('http://') || path.startsWith('https://')) {
    return NetworkImage(path);
  }
  return null;
}
