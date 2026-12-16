import 'dart:convert';

/// 仓库层 FRB 返回值的解码辅助。
///
/// Rust 侧（`breeze_core::db::repos`）已经把行还原成模型 `fromJson()` 需要的
/// 形状：日期是 ISO 字符串、布尔是 JSON bool、`List<String>` 是数组；这里只做
/// 一次 JSON 解码，不再有列级转换。
Map<String, dynamic> decodeJsonObject(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

/// 单条模型 JSON（`null` 表示未命中）。
T? decodeRecordJson<T>(
  String? json,
  T Function(Map<String, dynamic> json) fromJson,
) => json == null ? null : fromJson(decodeJsonObject(json));

/// 模型 JSON 数组。
List<T> decodeRecordsJson<T>(
  String json,
  T Function(Map<String, dynamic> json) fromJson,
) => <T>[
  for (final row in jsonDecode(json) as List)
    fromJson((row as Map).cast<String, dynamic>()),
];

/// `Map<String, int>` 形态的结果（各文件夹漫画数）。
Map<String, int> decodeIntMapJson(String json) => <String, int>{
  for (final entry in decodeJsonObject(json).entries)
    if (entry.value is num) entry.key: (entry.value as num).toInt(),
};

/// `Map<String, String>` 形态的结果（文件夹自动封面）。
Map<String, String> decodeStringMapJson(String json) => <String, String>{
  for (final entry in decodeJsonObject(json).entries)
    entry.key: '${entry.value}',
};
