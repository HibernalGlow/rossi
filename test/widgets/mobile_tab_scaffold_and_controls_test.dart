import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/mobile_nav_metrics.dart';
import 'package:zephyr/page/mobile_nav_strip.dart';
import 'package:zephyr/page/mobile_tab_scaffold.dart';
import 'package:zephyr/page/search/widget/searchable_list_scaffold.dart';
import 'package:zephyr/ui/components/nav_frames.dart';
import 'package:venire_design_system/venire_design_system.dart';

class _MountTracker extends StatefulWidget {
  const _MountTracker({required this.label, required this.mountedLabels});

  final String label;
  final List<String> mountedLabels;

  @override
  State<_MountTracker> createState() => _MountTrackerState();
}

class _MountTrackerState extends State<_MountTracker> {
  @override
  void initState() {
    super.initState();
    widget.mountedLabels.add(widget.label);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Text('page:${widget.label}')));
  }
}

class _TabHost extends StatefulWidget {
  const _TabHost({required this.mountedLabels, this.legacy = false});

  final bool legacy;

  final List<String> mountedLabels;

  @override
  State<_TabHost> createState() => _TabHostState();
}

class _TabHostState extends State<_TabHost> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return MobileTabScaffold(
      index: _index,
      useLegacyNavBar: widget.legacy,
      exitOnBack: false,
      onChanged: (next) => setState(() => _index = next),
      items: const [
        CalmNavItem(label: '首页', icon: Icons.home_outlined),
        CalmNavItem(label: '云收藏', icon: Icons.cloud_outlined),
        CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
        CalmNavItem(label: '更多', icon: Icons.apps_outlined),
      ],
      pages: [
        _MountTracker(label: 'home', mountedLabels: widget.mountedLabels),
        _MountTracker(label: 'cloud', mountedLabels: widget.mountedLabels),
        _MountTracker(label: 'shelf', mountedLabels: widget.mountedLabels),
        _MountTracker(label: 'more', mountedLabels: widget.mountedLabels),
      ],
    );
  }
}

ThemeData _theme() => CalmTheme.build(
  brightness: Brightness.light,
  layoutMode: CalmLayoutMode.phone,
);

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
    final prevEInk = eInkInstantRoutes;
    addTearDown(() => eInkInstantRoutes = prevEInk);
  });

  testWidgets('底栏五套资源各包含 15 帧非空矢量路径', (tester) async {
    final data = await tester.runAsync(() => NavFrames.shared);
    expect(data?.paths, hasLength(5));
    for (final frames in data!.paths.values) {
      expect(frames, hasLength(15));
      expect(frames.every((p) => !p.getBounds().isEmpty), isTrue);
    }
  });

  for (final legacy in [false, true]) {
    testWidgets('底栏点击、长按、复位和取消 legacy=$legacy', (tester) async {
      eInkInstantRoutes = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: _TabHost(mountedLabels: [], legacy: legacy),
        ),
      );
      await tester.pumpAndSettle();
      final icons = find.byType(NavFrameIcon);
      final target = icons.at(1);
      double scale() => tester
          .widget<AnimatedScale>(
            find.ancestor(of: target, matching: find.byType(AnimatedScale)),
          )
          .scale;
      double frame() => tester.widget<NavFrameIcon>(target).animation.value;
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 119));
      expect(scale(), 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(scale(), .9);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('page:cloud'), findsNothing);
      expect(scale(), .9);
      await gesture.up();
      await tester.pump();
      expect(frame(), closeTo(2 / 15, .001));
      await tester.pumpAndSettle();
      final repeat = await tester.startGesture(tester.getCenter(target));
      await tester.pump();
      expect(scale(), .9);
      await repeat.up();
      await tester.pump();
      expect(scale(), 1);
      expect(frame(), 1);
      final home = icons.first;
      final cancel = await tester.startGesture(tester.getCenter(home));
      await tester.pump(NavFrames.hold);
      await cancel.cancel();
      await tester.pumpAndSettle();
      expect(find.text('page:cloud'), findsOneWidget);
      await tester.tap(home);
      await tester.pump();
      expect(tester.widget<NavFrameIcon>(home).animation.value, 0);
      expect(find.text('page:home'), findsOneWidget);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('MobileTabScaffold 跨页切换保留页面动画且不挂载中间 tab', (tester) async {
    eInkInstantRoutes = false;
    final mounted = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: _TabHost(mountedLabels: mounted),
      ),
    );
    await tester.pumpAndSettle();
    expect(mounted, ['home']);

    final homeRestX = tester.getCenter(find.text('page:home')).dx;

    // 从首页(0)直接切到更多(3)，应有平滑过渡动画，且不应触发云收藏(1)与书架(2)的挂载。
    await tester.tap(find.text('更多'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(tester.getCenter(find.text('page:home')).dx, lessThan(homeRestX));
    expect(tester.getCenter(find.text('page:more')).dx, greaterThan(homeRestX));

    await tester.pumpAndSettle();

    expect(
      tester.getCenter(find.text('page:more')).dx,
      closeTo(homeRestX, 0.01),
    );
    expect(mounted, ['home', 'more']);
  });

  testWidgets('MobileTabScaffold 在墨水屏模式下去掉切换动画', (tester) async {
    eInkInstantRoutes = true;
    final mounted = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: _TabHost(mountedLabels: mounted),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<MobileNavStrip>(find.byType(MobileNavStrip)).instant,
      isTrue,
    );

    await tester.tap(find.text('云收藏'));
    await tester.pump();
    expect(find.text('page:cloud'), findsOneWidget);
  });

  testWidgets('CalmSegmentedControl 脱离 Material 祖先与未命中值均不崩溃且不误高亮', (
    tester,
  ) async {
    String? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Center(
          child: CalmSegmentedControl<String>(
            value: 'missing',
            onChanged: (v) => picked = v,
            options: const [
              (value: 'a', label: '甲', icon: Icons.star_outline),
              (value: 'b', label: '乙', icon: Icons.book_outlined),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect((tabBar.indicator as BoxDecoration).color, isNull);

    await tester.tap(find.text('乙'));
    await tester.pump();
    expect(picked, 'b');
  });

  testWidgets('SearchableListScaffold 展开搜索时按返回先关闭搜索框再退出页面', (tester) async {
    final observedQueries = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SearchableListScaffold(
                        title: '测试列表',
                        builder: (_, query) {
                          observedQueries.add(query);
                          return Center(child: Text('query:$query'));
                        },
                      ),
                    ),
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('测试列表'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pumpAndSettle();
    expect(find.text('query:abc'), findsOneWidget);

    // 第一次返回：仅收起搜索框并清空关键词，留在列表页。
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('测试列表'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('query:'), findsOneWidget);

    // 第二次返回：正常退出页面。
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
  });

  testWidgets('MobileTabScaffold 椭圆指示器随 Tab 数量自适应并滑动对齐', (tester) async {
    eInkInstantRoutes = false;

    Widget buildWithCount(int count) {
      return MaterialApp(
        theme: _theme(),
        home: StatefulBuilder(
          builder: (context, setState) {
            return _DynamicCountHost(count: count);
          },
        ),
      );
    }

    await tester.pumpWidget(buildWithCount(3));
    await tester.pumpAndSettle();

    var box = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(box.widthFactor, closeTo(1 / 3, 1e-6));
    final pillWidth3 = tester.getSize(find.byType(BackdropFilter)).width;

    final indicator = find.byKey(const ValueKey('mobile-indicator'));
    AlignmentGeometry alignment() => tester.widget<Align>(indicator).alignment;
    expect(alignment(), const AlignmentDirectional(-1.0, 0));

    await tester.tap(find.text('Tab 1'));
    await tester.pumpAndSettle();
    expect(alignment(), const AlignmentDirectional(0.0, 0));

    await tester.pumpWidget(buildWithCount(5));
    await tester.pumpAndSettle();

    box = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(box.widthFactor, closeTo(1 / 5, 1e-6));
    final pillWidth5 = tester.getSize(find.byType(BackdropFilter)).width;
    expect(pillWidth3, lessThan(pillWidth5));

    await tester.tap(find.text('Tab 4'));
    await tester.pumpAndSettle();
    expect(alignment(), const AlignmentDirectional(1.0, 0));

    final selectedRect = tester.getRect(find.text('Tab 4'));
    final unselectedRect = tester.getRect(find.text('Tab 0'));
    expect(selectedRect.top, closeTo(unselectedRect.top, 0.01));
    expect(selectedRect.bottom, closeTo(unselectedRect.bottom, 0.01));
  });

  testWidgets('MobileTabScaffold 底栏上方渐隐遮罩不拦截页面点击', (tester) async {
    eInkInstantRoutes = false;
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: MobileTabScaffold(
          index: 0,
          exitOnBack: false,
          onChanged: (_) {},
          items: const [
            CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
            CalmNavItem(label: '发现', icon: Icons.explore_outlined),
            CalmNavItem(label: '更多', icon: Icons.apps_outlined),
          ],
          pages: [
            Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  // 落在底栏上方渐隐遮罩延伸区（胶囊正上方）的位置
                  padding: const EdgeInsets.only(bottom: 72),
                  child: GestureDetector(
                    key: const ValueKey('scrim-pass-through-target'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => tapped = true,
                    child: const SizedBox(width: 120, height: 16),
                  ),
                ),
              ),
            ),
            const SizedBox.shrink(),
            const SizedBox.shrink(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('scrim-pass-through-target')));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('MobileTabScaffold 开启旧版导航栏时回退为贴底原版并保留页面动画', (tester) async {
    eInkInstantRoutes = false;
    var selected = 0;
    double? observedInset;

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: StatefulBuilder(
          builder: (context, setState) => MobileTabScaffold(
            index: selected,
            exitOnBack: false,
            useLegacyNavBar: true,
            onChanged: (next) => setState(() => selected = next),
            items: const [
              CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
              CalmNavItem(label: '发现', icon: Icons.explore_outlined),
              CalmNavItem(label: '更多', icon: Icons.apps_outlined),
            ],
            pages: [
              Builder(
                builder: (context) {
                  observedInset = MobileNavScope.maybeInsetOf(context);
                  return const Center(child: Text('page:shelf'));
                },
              ),
              const Center(child: Text('page:discover')),
              const Center(child: Text('page:more')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.extendBody, isFalse);
    expect(observedInset, 0);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    final shelfRestX = tester.getCenter(find.text('page:shelf')).dx;
    await tester.tap(find.text('更多'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(tester.getCenter(find.text('page:shelf')).dx, lessThan(shelfRestX));
    expect(
      tester.getCenter(find.text('page:more')).dx,
      greaterThan(shelfRestX),
    );

    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(
      tester.getCenter(find.text('page:more')).dx,
      closeTo(shelfRestX, 0.01),
    );
  });
}

class _DynamicCountHost extends StatefulWidget {
  const _DynamicCountHost({required this.count});

  final int count;

  @override
  State<_DynamicCountHost> createState() => _DynamicCountHostState();
}

class _DynamicCountHostState extends State<_DynamicCountHost> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final safeIndex = _index.clamp(0, widget.count - 1);
    return MobileTabScaffold(
      key: ValueKey(widget.count),
      index: safeIndex,
      exitOnBack: false,
      onChanged: (next) => setState(() => _index = next),
      items: [
        for (var i = 0; i < widget.count; i++)
          CalmNavItem(label: 'Tab $i', icon: Icons.circle_outlined),
      ],
      pages: [
        for (var i = 0; i < widget.count; i++) Center(child: Text('Page $i')),
      ],
    );
  }
}
