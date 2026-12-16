import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  Widget wrapApp({
    required Size size,
    required Widget child,
    CalmLayoutMode? themeLayoutMode,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    return MediaQuery(
      data: MediaQueryData(size: size, textScaler: textScaler),
      child: MaterialApp(
        theme: CalmTheme.build(
          brightness: Brightness.light,
          layoutMode: themeLayoutMode,
        ),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('单行输入在不同屏幕和文字缩放下保持垂直居中', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in const [
      Size(360, 720),
      Size(900, 1200),
      Size(1440, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.view.display.size = size;
      tester.view.display.devicePixelRatio = 1;
      for (final scale in [1.0, 1.5]) {
        await tester.pumpWidget(
          wrapApp(
            size: size,
            textScaler: TextScaler.linear(scale),
            child: const Center(child: CalmTextField(hintText: '文件夹')),
          ),
        );
        await tester.enterText(find.byType(EditableText), '文件夹 Abc');
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byType(EditableText)).dy,
          closeTo(tester.getCenter(find.byType(CalmTextField)).dy, 1),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });

  group('CalmMetrics layout mode resolution (by system display)', () {
    testWidgets(
      'desktop stays desktop on a normal monitor even when the app window is resized narrow',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.display.size = const Size(1920, 1080);
        tester.view.display.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1200, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        CalmMetrics? wide;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(1200, 820),
            child: Builder(
              builder: (context) {
                wide = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(wide, same(CalmMetrics.desktop));

        // 桌面端把软件窗口拖窄到 400×700，所在系统显示器仍是 1920×1080，应保持桌面紧致字号。
        tester.view.physicalSize = const Size(400, 700);
        CalmMetrics? narrowWindow;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(400, 700),
            child: Builder(
              builder: (context) {
                narrowWindow = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(narrowWindow, same(CalmMetrics.desktop));

        // 若系统显示器本身是极小屏（如 800×480 逻辑尺寸，shortestSide < 600），才切到 phone。
        tester.view.display.size = const Size(800, 480);
        CalmMetrics? tinyDisplay;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(800, 480),
            child: Builder(
              builder: (context) {
                tinyDisplay = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(tinyDisplay, same(CalmMetrics.phone));
      },
    );

    testWidgets(
      'mobile uses display shortestSide (phone portrait/landscape vs tablet split-screen)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.display.devicePixelRatio = 3.0;
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        // 手机竖屏：390×844 logical (1170×2532 physical @3x)
        tester.view.display.size = const Size(1170, 2532);
        tester.view.physicalSize = const Size(1170, 2532);
        CalmMetrics? portraitPhone;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(390, 844),
            child: Builder(
              builder: (context) {
                portraitPhone = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(portraitPhone, same(CalmMetrics.phone));

        // 手机横屏：844×390 logical
        tester.view.display.size = const Size(2532, 1170);
        tester.view.physicalSize = const Size(2532, 1170);
        CalmMetrics? landscapePhone;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(844, 390),
            child: Builder(
              builder: (context) {
                landscapePhone = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(landscapePhone, same(CalmMetrics.phone));

        // 平板屏幕 800×1280 logical，即使分屏小窗宽仅 380dp，仍按系统显示器判为 tablet。
        tester.view.display.devicePixelRatio = 2.0;
        tester.view.devicePixelRatio = 2.0;
        tester.view.display.size = const Size(1600, 2560);
        tester.view.physicalSize = const Size(760, 2560);
        CalmMetrics? splitScreenTablet;
        await tester.pumpWidget(
          wrapApp(
            size: const Size(380, 1280),
            child: Builder(
              builder: (context) {
                splitScreenTablet = context.calmMetrics;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(splitScreenTablet, same(CalmMetrics.tablet));
      },
    );
  });

  group('CalmUI typography scaling', () {
    test('CalmTheme.build applies layoutMode to TextTheme and Tooltip', () {
      final desktopTheme = CalmTheme.build(
        brightness: Brightness.light,
        layoutMode: CalmLayoutMode.desktop,
      );
      final phoneTheme = CalmTheme.build(
        brightness: Brightness.light,
        layoutMode: CalmLayoutMode.phone,
      );

      expect(desktopTheme.textTheme.titleLarge?.fontSize, 17);
      expect(phoneTheme.textTheme.titleLarge?.fontSize, 22);
      expect(desktopTheme.textTheme.titleMedium?.fontSize, 14.5);
      expect(phoneTheme.textTheme.titleMedium?.fontSize, 16);
      expect(desktopTheme.textTheme.titleSmall?.fontSize, 13);
      expect(phoneTheme.textTheme.titleSmall?.fontSize, 14);
      expect(desktopTheme.textTheme.bodyMedium?.fontSize, 12.5);
      expect(phoneTheme.textTheme.bodyMedium?.fontSize, 14);
      expect(desktopTheme.textTheme.bodySmall?.fontSize, 11.5);
      expect(phoneTheme.textTheme.bodySmall?.fontSize, 12);
      expect(desktopTheme.textTheme.labelSmall?.fontSize, 10.5);
      expect(phoneTheme.textTheme.labelSmall?.fontSize, 11);
      expect(desktopTheme.tooltipTheme.textStyle?.fontSize, 11.5);
      expect(phoneTheme.tooltipTheme.textStyle?.fontSize, 12);
    });

    testWidgets('core components render larger text on phone than desktop', (
      tester,
    ) async {
      Widget buildShowcase() => ListView(
        children: [
          const CalmAppBar(title: '顶栏标题', subtitle: '副标题'),
          const CalmSectionHeader(title: '分组标题', countText: '12'),
          const CalmListTile(title: '列表标题', subtitle: '列表副标题'),
          CalmButton(label: '主要按钮', onPressed: () {}),
          const CalmBadge(label: '连载中'),
          const CalmTextField(hintText: '搜索漫画'),
          CalmBottomNavBar(
            items: const [
              CalmNavItem(
                label: '书架',
                icon: Icons.menu_book_outlined,
                badgeCount: 3,
              ),
              CalmNavItem(label: '更多', icon: Icons.more_horiz_rounded),
            ],
            currentIndex: 0,
            onChanged: (_) {},
          ),
        ],
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.display.devicePixelRatio = 1.0;
      tester.view.devicePixelRatio = 1.0;
      tester.view.display.size = const Size(1920, 1080);
      tester.view.physicalSize = const Size(1200, 820);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrapApp(size: const Size(1200, 820), child: buildShowcase()),
      );

      double fontSizeOf(String text) =>
          tester.widget<Text>(find.text(text)).style!.fontSize!;

      final desktopAppBar = fontSizeOf('顶栏标题');
      final desktopListTitle = fontSizeOf('列表标题');
      final desktopListSubtitle = fontSizeOf('列表副标题');
      final desktopButton = fontSizeOf('主要按钮');
      final desktopBadge = fontSizeOf('连载中');
      final desktopNav = fontSizeOf('书架');

      expect(desktopAppBar, 14.5);
      expect(desktopListTitle, 12.5);
      expect(desktopListSubtitle, 11);
      expect(desktopButton, 12);
      expect(desktopBadge, 10.5);
      expect(desktopNav, 10);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.display.devicePixelRatio = 3.0;
      tester.view.devicePixelRatio = 3.0;
      tester.view.display.size = const Size(1170, 2532);
      tester.view.physicalSize = const Size(1170, 2532);
      await tester.pumpWidget(
        wrapApp(size: const Size(390, 844), child: buildShowcase()),
      );
      await tester.pumpAndSettle();

      expect(fontSizeOf('顶栏标题'), 20);
      expect(fontSizeOf('列表标题'), 16);
      expect(fontSizeOf('列表副标题'), 14);
      expect(fontSizeOf('主要按钮'), 14);
      expect(fontSizeOf('连载中'), 11);
      expect(fontSizeOf('书架'), 12);
    });

    testWidgets(
      'phone components expand gracefully under large system text scaling',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapApp(
            size: const Size(390, 844),
            themeLayoutMode: CalmLayoutMode.phone,
            textScaler: const TextScaler.linear(1.4),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const CalmAppBar(title: '设置', subtitle: '大字号测试'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CalmButton(label: '确认操作', onPressed: () {}),
                    const CalmBadge(label: '连载中', dot: true),
                    CalmFilterChip(
                      label: '已离线',
                      selected: true,
                      onSelected: (_) {},
                    ),
                    CalmInputChip(label: '搜索词', onDeleted: () {}),
                  ],
                ),
                const SizedBox(height: 8),
                const CalmTextField(hintText: '输入关键词', errorText: '格式不正确'),
                const SizedBox(height: 8),
                CalmDialogSurface(
                  title: '弹窗标题',
                  subtitle: '弹窗副标题',
                  badge: 'BETA',
                  body: const Text('正文内容随手机字号放大'),
                  actions: [
                    CalmButton(
                      label: '取消',
                      variant: CalmButtonVariant.ghost,
                      onPressed: () {},
                    ),
                    CalmButton(
                      label: '确定',
                      variant: CalmButtonVariant.primary,
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.widgetWithText(CalmButton, '确认操作')).height,
          greaterThanOrEqualTo(CalmMetrics.phone.buttonSmHeight),
        );
      },
    );
  });
}
