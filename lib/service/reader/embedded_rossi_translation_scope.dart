import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 嵌入式 Rossi 子树的翻译注入，不占用 slang 的全局 GlobalKey。
///
/// `TranslationProvider` 会在 slang_flutter 的 `_GlobalKeyHandler` 里按
/// baseLocale 复用同一个 `GlobalKey`，全进程只允许挂载一个。统一壳用
/// `IndexedStack` 保活 Rossi 工作区时，Ptilo 再内嵌阅读器 / 阅读设置就会构造
/// 第二个 Provider；两个相同 GlobalKey 会让已挂载的整棵子树被反复重排：
/// debug 下逐帧报「Multiple widgets used the same GlobalKey」，release 下设置页
/// 与阅读器卡死，甚至把带 GPU 纹理的阅读器子树拆挂到崩溃。
///
/// 这里只注入同类型的 [InheritedLocaleData]，由本组件监听 locale 流并加载翻译，
/// 语义与 `TranslationProvider` 一致，但不注册任何 GlobalKey，可安全地与外层
/// 的 `TranslationProvider` 共存。
class EmbeddedRossiTranslationScope extends StatefulWidget {
  const EmbeddedRossiTranslationScope({super.key, required this.child});

  final Widget child;

  @override
  State<EmbeddedRossiTranslationScope> createState() =>
      _EmbeddedRossiTranslationScopeState();
}

class _EmbeddedRossiTranslationScopeState
    extends State<EmbeddedRossiTranslationScope> {
  late AppLocale _locale = LocaleSettings.currentLocale;
  StreamSubscription<AppLocale>? _localeSub;

  @override
  void initState() {
    super.initState();
    _localeSub = LocaleSettings.getLocaleStream().distinct().listen(_onLocale);
  }

  Future<void> _onLocale(AppLocale locale) async {
    await LocaleSettings.instance.loadLocale(locale);
    if (!mounted || locale == _locale) return;
    setState(() => _locale = locale);
  }

  @override
  void dispose() {
    _localeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InheritedLocaleData<AppLocale, Translations>(
      translations: LocaleSettings.instance.getTranslations(_locale),
      child: widget.child,
    );
  }
}
