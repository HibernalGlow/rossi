import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/workspace/model/workspace_startup.dart';

/// 保留 AutoRoute 上下文，让泳道内复用的上游页面还能使用自己的路由。
void openConfiguredWorkspace(BuildContext context) {
  final setting = context.read<GlobalSettingCubit>().state;
  final hostsMobile = workspaceHostsMobileView(
    desktopPlatform: isWorkspaceDesktopPlatform(defaultTargetPlatform),
    narrowHostsMobile: setting.workspaceDesktopNarrowHostsMobile,
    mobileHostsDesktop: setting.workspaceMobileHostsDesktop,
    desktopHostsMobile: setting.workspaceDesktopHostsMobile,
    windowWidth: MediaQuery.sizeOf(context).width,
    narrowWidth: setting.navigationSetting.narrowNavigationWidth,
  );
  context.pushRoute(
    hostsMobile ? const WorkspaceMobileHomeRoute() : BreezeWorkspaceRoute(),
  );
}
