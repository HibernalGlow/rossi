part of '../file_manager_card_test.dart';

// 打点与

/// 主页不再是独立的 IconButton，而是导航掌里的一片多边形热区。
///
/// 它没有自己的图标（可见的只是底部一道横杠），所以按 Tooltip 文案找；
/// 而它的**矩形是整只掌**，中心被刷新圆键占着 —— 想点到「下区」必须
/// 自己算一个落在梯形里的点，直接 `tester.tap(finder)` 会点到刷新。
Finder _homeRegion() => find.byTooltip(RegExp('^主页'));

/// 主页热区（掌形下部的梯形）里的一个点：宽度的中间、高度的 85%。
Offset _homeRegionPoint(WidgetTester tester) {
  final rect = tester.getRect(_homeRegion());
  return Offset(rect.center.dx, rect.top + rect.height * 0.85);
}

Future<void> _tapHomeRegion(WidgetTester tester) async {
  final target = _homeRegion();
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tapAt(_homeRegionPoint(tester));
  await tester.pumpAndSettle();
}

Future<void> _longPressHomeRegion(WidgetTester tester) async {
  final target = _homeRegion();
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.longPressAt(_homeRegionPoint(tester));
  await tester.pumpAndSettle();
}

/// 掌形里某个方向的落点：把归一化坐标映射到掌的矩形上。
Offset _padPoint(WidgetTester tester, Offset normalized) {
  final rect = tester.getRect(find.byType(FileManagerNavigationPad));
  return Offset(
    rect.left + rect.width * normalized.dx,
    rect.top + rect.height * normalized.dy,
  );
}

Future<GlobalSettingCubit> _pumpCard(
  WidgetTester tester, {
  double width = 340,
  GlobalSettingCubit? settings,
  // 遍历进行中的用例要自己控制帧（进度条一直在动，`pumpAndSettle` 永远不落地）。
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(1000, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final cubit = settings ?? _TestGlobalSettingCubit();
  await tester.pumpWidget(
    BlocProvider<GlobalSettingCubit>.value(
      value: cubit,
      child: MaterialApp(
        localizationsDelegates: const [flutter.DefaultMaterialLocalizations.delegate],
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: FileManagerCard(isExpanded: true, onToggle: () {}),
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return cubit;
}

Future<void> _openTree(WidgetTester tester) async {
  final menu = find.byTooltip('内容布局：内容视图');
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('树形视图'));
  await tester.pumpAndSettle();
}

Future<void> _openTabMenu(
  WidgetTester tester,
  String title, {
  bool longPress = false,
}) async {
  final tab = find.widgetWithText(InputChip, title);
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  if (longPress) {
    await tester.longPress(tab);
  } else {
    await tester.tap(
      tab,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
  }
  await tester.pumpAndSettle();
}
