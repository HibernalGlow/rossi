import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/src/rust/api/qjs.dart';

/// 用来简化调用，将繁体中文转换为简体中文/包括日本汉字
String t2s(String text) {
  try {
    // 第一步：日文汉字 → 繁体中文
    final step1 = openccConvert(text: text, config: 'jp2t.json');
    // 第二步：繁体中文 → 简体中文
    return openccConvert(text: step1, config: 'tw2sp.json');
  } catch (e) {
    return text;
  }
}

/// 列表搜索归一化结果的缓存：追更 / 订阅这类本地列表每次按键都会重新过滤，
/// 同一条标题不该反复跨 FFI 转换。
final Map<String, String> _searchNormalizeCache = {};

/// 列表搜索用的归一化文本：忽略大小写，并做繁简无关转换（与书架搜索同口径）。
///
/// 固定转简体：搜索需要的是「繁简无关」而不是用户的显示偏好，
/// 因此与 `globalSetting.chineseConvertMode` 无关。
String normalizeSearchText(String text) {
  final lower = text.trim().toLowerCase();
  if (lower.isEmpty) return '';
  final cached = _searchNormalizeCache[lower];
  if (cached != null) return cached;
  final converted = t2s(lower);
  if (_searchNormalizeCache.length > 4000) _searchNormalizeCache.clear();
  _searchNormalizeCache[lower] = converted;
  return converted;
}

/// 显示层繁简转换缓存：底层走 Rust FFI（opencc），配置加载后转换本身快，
/// 但跨语言调用仍有固定开销。列表滚动时同一标题每帧 build 都会调一次，
/// 这里按「模式|原文」缓存，切换设置后自然 miss。
/// 注意：t2s 不走这里——屏蔽词是低频调用；列表搜索走 [normalizeSearchText]，
/// 用另一套缓存。
final Map<String, String> _displayConvertCache = {};

/// 按全局设置转换漫画文本用于显示;关闭时原样返回。
/// 与 t2s 的区别:t2s 固定转简体(用于搜索/屏蔽词的繁简无关匹配),
/// 本函数受用户「简繁转换」开关控制,仅作用于显示层。
/// 上游 d9b9bfc34 起带结果缓存,避免长列表每帧重复过 opencc;
/// [mode] 可由已订阅设置的 Widget 传入,省掉每段文本的重复读库,
/// 不传则现读全局设置。缓存键含模式名,切模式不会串台。
String convertChineseForDisplay(String text, {ChineseConvertMode? mode}) {
  if (text.isEmpty) return text;
  if (mode == null) {
    try {
      mode = globalSetting.chineseConvertMode;
    } catch (_) {
      // 这个函数挂在 build 链路上（卡片标题、胶囊标签都会调），而设置读的是
      // ObjectBox：数据库还没打开（启动早期、组件预览、单测）时不该让整排
      // 组件跟着抛。拿不到设置就按「关闭」处理，显示的仍是原文。
      return text;
    }
  }
  if (mode == ChineseConvertMode.off) return text;
  final key = '${mode.name}|$text';
  final cached = _displayConvertCache[key];
  if (cached != null) return cached;
  final converted = openccConvert(text: text, config: mode.openccConfig);
  if (_displayConvertCache.length > 2000) _displayConvertCache.clear();
  _displayConvertCache[key] = converted;
  return converted;
}
