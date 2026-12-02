import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 手机书架网格自定义列数。
///
/// 仅本机 UI 偏好，存 SharedPreferences，不进 SQLite 全局设置，也不参与同步。
/// 平板与桌面始终按屏宽自适应，不读取该值。
class BookshelfGridPreference {
  BookshelfGridPreference._();

  static const String _key = 'bookshelf_grid_columns';

  /// 0 表示按屏宽自适应；2-5 为自定义列数。
  static final ValueNotifier<int> columns = ValueNotifier<int>(0);

  static Future<void>? _loading;

  /// 仅接受 2-5，其余（含 0）一律视为自适应。
  static int normalize(int value) => value >= 2 && value <= 5 ? value : 0;

  /// 手机书架生效的固定列数；null 表示自适应。
  static int? get customColumns {
    final value = normalize(columns.value);
    return value == 0 ? null : value;
  }

  static Future<void> ensureLoaded() => _loading ??= _load();

  @visibleForTesting
  static void resetForTest() {
    _loading = null;
    columns.value = 0;
  }

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    columns.value = normalize(prefs.getInt(_key) ?? 0);
  }

  static Future<void> save(int value) async {
    final normalized = normalize(value);
    columns.value = normalized;
    final prefs = await SharedPreferences.getInstance();
    if (normalized == 0) {
      await prefs.remove(_key);
    } else {
      await prefs.setInt(_key, normalized);
    }
  }
}
