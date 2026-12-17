/// 同一作用域（如章节 key）的同一种导航错误只提示一次；该作用域成功过一次后重置。
class ReaderNavigationNoticeOnce {
  final Map<String, Set<String>> _shown = <String, Set<String>>{};

  /// 首次见到 `(scope, message)` 返回 `true`（允许向用户提示），之后返回 `false`。
  bool claim(String scope, String message) =>
      _shown.putIfAbsent(scope, () => <String>{}).add(message);

  /// [scope] 成功完成一次导航后调用：清除已提示记录，后续再失败时照常提示。
  void forget(String scope) => _shown.remove(scope);

  void clear() => _shown.clear();
}

/// 漫画阅读器异步章节导航（选章 / 换章 / 跳章 / 自动装载）的统一错误边界。
///
/// 仅捕获运行期 [Exception]，编程错误（[Error]）继续上抛以免掩盖缺陷。
Future<void> guardReaderChapterNavigation(
  String operation,
  Future<void> Function() body, {
  required bool Function() isMounted,
  required void Function(String operation, Exception error, StackTrace stack)
  onLog,
  required String Function(Exception error) formatMessage,
  required void Function(String message) onNotify,
  void Function()? onFailure,
  ReaderNavigationNoticeOnce? notice,
  String noticeScope = '',
  bool Function()? succeeded,
}) async {
  try {
    await body();
    if (notice != null && succeeded != null && succeeded()) {
      notice.forget(noticeScope);
    }
  } on Exception catch (error, stack) {
    onFailure?.call();
    onLog(operation, error, stack);
    if (!isMounted()) return;
    final message = formatMessage(error);
    if (notice != null && !notice.claim(noticeScope, message)) return;
    onNotify(message);
  }
}
