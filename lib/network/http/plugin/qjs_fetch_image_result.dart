import 'dart:typed_data';

import 'package:typed_data/typed_buffers.dart' as typed_data;

class QjsFetchImageHttpResult {
  const QjsFetchImageHttpResult({
    required this.source,
    required this.bytes,
    this.statusCode,
    this.responseBodyLength,
    this.responseHeaders = const {},
    this.error,
  });

  static const int cborVersion = 1;

  final String source;
  final Uint8List bytes;
  final int? statusCode;
  final int? responseBodyLength;
  final Map<String, String> responseHeaders;
  final String? error;

  factory QjsFetchImageHttpResult.fromCbor(
    Object? decoded, {
    required String source,
  }) {
    if (decoded is! Map) {
      throw const FormatException('图片请求结果 CBOR 不是对象');
    }

    final version = _readInt(decoded['version'], field: 'version');
    if (version != cborVersion) {
      throw FormatException('不支持的图片请求结果 CBOR 版本: $version');
    }

    return QjsFetchImageHttpResult(
      source: source,
      bytes: _readBytes(decoded['bytes']),
      statusCode: _readNullableInt(decoded['statusCode'], field: 'statusCode'),
      responseBodyLength: _readNullableInt(
        decoded['responseBodyLength'],
        field: 'responseBodyLength',
      ),
      responseHeaders: _readStringMap(decoded['responseHeaders']),
      error: _readNullableString(decoded['error'], field: 'error'),
    );
  }

  static Uint8List _readBytes(Object? value) {
    if (value is Uint8List) {
      return value;
    }
    if (value is typed_data.Uint8Buffer) {
      return value.buffer.asUint8List(value.offsetInBytes, value.lengthInBytes);
    }
    if (value is List) {
      return Uint8List.fromList(value is List<int> ? value : value.cast<int>());
    }
    throw const FormatException('图片请求结果缺少 bytes 字段');
  }

  static int _readInt(Object? value, {required String field}) {
    if (value is int) {
      return value;
    }
    if (value is BigInt) {
      return value.toInt();
    }
    throw FormatException('图片请求结果字段 $field 不是整数');
  }

  static int? _readNullableInt(Object? value, {required String field}) {
    if (value == null) {
      return null;
    }
    return _readInt(value, field: field);
  }

  static String? _readNullableString(Object? value, {required String field}) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      return value;
    }
    throw FormatException('图片请求结果字段 $field 不是字符串');
  }

  static Map<String, String> _readStringMap(Object? value) {
    if (value == null) return const {};
    if (value is! Map) {
      throw const FormatException('图片请求结果字段 responseHeaders 不是对象');
    }
    return Map.unmodifiable(
      value.map((key, item) {
        if (key is! String || item is! String) {
          throw const FormatException('图片请求结果字段 responseHeaders 格式无效');
        }
        return MapEntry(key, item);
      }),
    );
  }
}
