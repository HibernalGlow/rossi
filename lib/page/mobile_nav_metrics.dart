import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 移动端悬浮底栏的几何参数。
///
/// 这些值同时被底栏和页面滚动内容使用，避免两边各写一套魔法数字。
/// 高度 = 上下各 4px 内边距 + 54px 胶囊内容高度。
const double kMobileNavBarHeight = 62;
const double kMobileNavBottomGap = 8;
const double kMobileNavExtraGap = 8;

/// 底栏上方延伸出的渐隐遮罩高度（仅视觉过渡，不阻挡页面点击与滚动）。
const double kMobileNavScrimTopExtend = 18;

/// 单个底栏 Tab 的目标最大宽度（含椭圆内边距外每槽分配宽度），用于少 Tab 时收缩胶囊长度。
const double kMobileNavSlotMaxWidth = 78;

/// 悬浮底栏在页面底部占用的总高度（含系统安全区和一点额外间距）。
double mobileNavContentInset(BuildContext context) {
  final systemBottom = MediaQuery.paddingOf(context).bottom;
  return kMobileNavBarHeight +
      math.max(systemBottom, kMobileNavBottomGap) +
      kMobileNavExtraGap;
}

/// 让移动端 tab 页面知道自己上方悬浮着底栏。
///
/// 页面容器只用 [maybeInsetOf] 读取；平板/桌面布局不包这个 scope，因此
/// 不会凭空多出一段底部空白。
class MobileNavScope extends InheritedWidget {
  const MobileNavScope({
    super.key,
    required this.contentInset,
    required super.child,
  });

  final double contentInset;

  static double maybeInsetOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MobileNavScope>()
            ?.contentInset ??
        0;
  }

  @override
  bool updateShouldNotify(MobileNavScope oldWidget) {
    return contentInset != oldWidget.contentInset;
  }
}
