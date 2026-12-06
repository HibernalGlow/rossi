import 'package:zephyr/service/download/download_asset_store.dart';

/// 图片下载结果与异常类型。
///
/// 从 `picture.dart` 抽出：这些类型被 UI 层与下载队列广泛引用，
/// 与取图流程本身无耦合，单独成文件后 `picture.dart` 才能守住 1000 行上限。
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
    this.byteLength = 0,
  });

  final DownloadPictureResultStatus status;
  final String path;
  final DownloadAssetLocation? location;
  final Object? error;
  final StackTrace? errorStackTrace;

  /// 本次网络下载的图片字节数；复用已有文件（existing）或失败时为 0。
  final int byteLength;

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
