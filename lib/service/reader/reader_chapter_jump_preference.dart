import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 跨章节跳转前是否弹出确认。
///
/// 仅本机 UI 偏好，存 SharedPreferences，不进 SQLite 全局设置，也不参与同步。
/// 默认 **关闭**：点到上一章／下一章、或在首尾页过卷时直接跳转，不再二次确认。
class ReaderChapterJumpPreference {
  ReaderChapterJumpPreference._();

  static const String _key = 'reader_confirm_chapter_jump';

  static final ValueNotifier<bool> confirmBeforeJump = ValueNotifier<bool>(
    false,
  );

  static Future<void>? _loading;

  static Future<void> ensureLoaded() => _loading ??= _load();

  @visibleForTesting
  static void resetForTest() {
    _loading = null;
    confirmBeforeJump.value = false;
  }

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    confirmBeforeJump.value = prefs.getBool(_key) ?? false;
  }

  static Future<void> save(bool value) async {
    confirmBeforeJump.value = value;
    final prefs = await SharedPreferences.getInstance();
    if (value) {
      await prefs.setBool(_key, true);
    } else {
      await prefs.remove(_key);
    }
  }
}
