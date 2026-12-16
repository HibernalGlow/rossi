import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 普通弹窗和自带状态的面板共用同一路由：手机从底部滑入，宽屏居中显示。
Future<T?> showCalmPanelDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, bool isBottomSheet) builder,
  double maxWidth = 420,
  bool barrierDismissible = true,
}) async {
  final isPhone = MediaQuery.sizeOf(context).width < 600;
  // 弹层及其遮罩需要覆盖整个窗口，包括标签页导航器外的底栏。
  final navigator = Navigator.of(context, rootNavigator: true);
  // 跨 Navigator 边界也要把主题与 CalmColors 一起带进弹窗子树。
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final localizations = MaterialLocalizations.of(context);

  final TransitionRoute<T> route;
  if (isPhone) {
    route = ModalBottomSheetRoute<T>(
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      isDismissible: barrierDismissible,
      enableDrag: barrierDismissible,
      capturedThemes: themes,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: builder(ctx, isPhone),
      ),
    );
  } else {
    route = DialogRoute<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: context.calm.shadowColor.withValues(alpha: 0.28),
      themes: themes,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: builder(ctx, isPhone),
        ),
      ),
    );
  }

  final result = await navigator.push<T>(route);
  // push 的 future 在 pop() 瞬间完成，completed 在路由 dispose（子树已
  // unmount）后才完成，这里必须等它，否则调用方的 controller.dispose() 会
  // 撞上退场动画期间的 CalmTextField 重建。
  await route.completed;
  return result;
}

