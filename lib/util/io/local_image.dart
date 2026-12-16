/// 本地图片源（按平台选择实现）。
///
/// 原生平台图片来自磁盘路径（`FileImage`）；Web 没有文件系统，图片由
/// `breeze-server` 代理成 HTTP URL（见 `picture.dart` 的 Web 分支），
/// 因此用 `NetworkImage` 渲染。
///
/// 只有 [localImageProvider] 需要分平台，[localImage] 是两边共用的渲染包装。
library;

import 'package:flutter/widgets.dart';

import 'package:zephyr/util/io/local_image_io.dart'
    if (dart.library.js_interop) 'package:zephyr/util/io/local_image_stub.dart'
    as image_source;

/// 图片取不到时的兜底资源（与各页面失败态占位保持一致）。
const String kLocalImageFallbackAsset = 'asset/image/assets/default_cover.png';

/// 把图片路径转成 [ImageProvider]；给不出来源时返回 null。
///
/// 原生返回 `FileImage`（HTTP 地址走 `NetworkImage`）；Web 只认 HTTP 地址，
/// 其余返回 null，由 [localImage] 渲染兜底占位。
ImageProvider? localImageProvider(String? source) =>
    image_source.localImageProvider(source);

/// 渲染一张本地/远端图片，参数与 `Image.file` 的常用子集保持一致。
///
/// 取不到来源时退回 [kLocalImageFallbackAsset]，避免在浏览器里对空路径报错。
Widget localImage(
  String? source, {
  BoxFit? fit,
  double? width,
  double? height,
  int? cacheWidth,
  AlignmentGeometry alignment = Alignment.center,
  bool gaplessPlayback = false,
  ImageFrameBuilder? frameBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  final provider = localImageProvider(source);
  if (provider == null) {
    return Image.asset(
      kLocalImageFallbackAsset,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: errorBuilder,
    );
  }
  return Image(
    image: cacheWidth == null
        ? provider
        : ResizeImage(provider, width: cacheWidth),
    fit: fit,
    width: width,
    height: height,
    alignment: alignment,
    gaplessPlayback: gaplessPlayback,
    frameBuilder: frameBuilder,
    errorBuilder: errorBuilder,
  );
}
