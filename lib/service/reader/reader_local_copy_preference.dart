import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 设备存储偏好，不随书同步。只在打开本地书时读取。
class ReaderLocalCopyPreference {
  ReaderLocalCopyPreference._();

  static const _key = 'reader_copy_to_internal_storage';
  static const _defaultEnabled = true;
  static final enabled = ValueNotifier(_defaultEnabled);
  static Future<void>? _loading;

  static Future<void> ensureLoaded() => _loading ??= _load();

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_key) ?? _defaultEnabled;
  }

  static Future<void> save(bool value) async {
    await ensureLoaded();
    enabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }

  @visibleForTesting
  static void resetForTest() {
    _loading = null;
    enabled.value = _defaultEnabled;
  }
}
