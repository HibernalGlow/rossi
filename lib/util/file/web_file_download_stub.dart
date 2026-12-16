/// 原生平台占位实现：没有浏览器下载能力。
library;

import 'dart:typed_data';

/// 原生平台不支持浏览器下载，返回 false。
bool downloadBytesInBrowser(
  Uint8List bytes,
  String fileName, {
  String mimeType = 'application/octet-stream',
}) {
  return false;
}
