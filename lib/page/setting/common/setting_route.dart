import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/popup_panel.dart';

bool get _useNativeMobileSettingRoute =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// 设置子页面沿用路由守卫与返回保护：
/// - 移动端（Android / iOS）走原生 [MaterialPageRoute]，避免全屏弹层逐帧裁剪缩放掉帧，
///   同时完整保留系统侧滑返回手势；
/// - 桌面端沿用统一弹层（[CommonPopupRoute]）。
Route<T> settingAutoRoute<T>(
  BuildContext context,
  Widget child,
  AutoRoutePage<T> page,
) => settingPageRoute<T>(
  context: context,
  settings: page,
  builder: (_) => child,
);

Route<T> settingPageRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  if (_useNativeMobileSettingRoute) {
    if (eInkInstantRoutes) {
      return PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    }
    return MaterialPageRoute<T>(settings: settings, builder: builder);
  }

  final navigator = Navigator.of(context);
  final box = navigator.context.findRenderObject();
  final pointer = PopupPointerOrigin.last;
  final origin = pointer != null && box is RenderBox
      ? box.globalToLocal(pointer)
      : MediaQuery.sizeOf(context).center(Offset.zero);
  return CommonPopupRoute<T>(
    settings: settings,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    anchorOf: () => Rect.fromCenter(center: origin, width: 48, height: 48),
    fullscreen: true,
    builder: builder,
  );
}
