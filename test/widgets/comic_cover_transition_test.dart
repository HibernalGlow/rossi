import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:zephyr/page/mobile_tab_scaffold.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

/// 飞行卡片会把自己的封面前景再叠一层：
/// 源卡片始终只有一份，飞行期间会多出一份，用来判断飞行卡片是否在场。
const _foregroundKey = ValueKey('test_cover_foreground');

const _cardKey = ValueKey('test_source_cover');

const _detailCoverKey = ValueKey('test_detail_cover');

/// 把点击时生成的转场对象带出页面，便于断言吊销状态。
class _FlightHolder {
  ComicCoverFlight? value;
}

ComicCoverFlight _flightFrom(
  BuildContext card, {
  String title = '',
  Widget? foreground,
}) {
  final snapshot = CoverWidget.snapshot(card);
  final start = snapshot?.bounds;
  final sourceRoute = ModalRoute.of(card);
  final anchor = start == null
      ? null
      : ComicCoverFlight.scrollAnchor(card, start, trackViewport: true);
  return ComicCoverFlight(
    title: title,
    image: snapshot?.image,
    start: start,
    sourceRoute: sourceRoute,
    sourceBounds: () => CoverWidget.snapshot(card)?.bounds,
    sourceAnchor: anchor,
    foreground: foreground,
  );
}

Widget _app({required Widget home, List<NavigatorObserver>? observers}) {
  return MaterialApp(
    theme: CalmTheme.build(brightness: Brightness.light),
    navigatorObservers: observers ?? [ComicCoverFlightObserver()],
    home: home,
  );
}

Widget _action(String label, void Function(BuildContext context) onPressed) {
  return Builder(
    builder: (context) =>
        TextButton(onPressed: () => onPressed(context), child: Text(label)),
  );
}

Widget _popAction(String label) =>
    _action(label, (context) => Navigator.of(context).pop());

/// 飞行卡片绘制次数：源卡片自带一份前景，飞行时再多一份。
int _foregroundCopies(WidgetTester tester) =>
    find.byKey(_foregroundKey, skipOffstage: false).evaluate().length;

/// 源卡片外层显隐：飞行期间隐藏，返程结束后恢复。
double _sourceOpacity(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byKey(_cardKey, skipOffstage: false),
    matching: find.byType(Opacity, skipOffstage: false),
  );
  return tester.widgetList<Opacity>(finder).first.opacity;
}

/// 详情封面显隐：0 表示封面正由飞行卡片绘制，1 表示走普通页面退场。
double _detailCoverOpacity(WidgetTester tester) {
  final finder = find
      .ancestor(
        of: find.byKey(_detailCoverKey, skipOffstage: false),
        matching: find.byType(Opacity, skipOffstage: false),
      )
      .first;
  return tester.widget<Opacity>(finder).opacity;
}

/// 卡片所在的列表页：一张真实封面的卡片，点击时按线上路径生成转场。
class _ListPage extends StatelessWidget {
  const _ListPage({
    required this.holder,
    this.topPadding = 0,
    this.detailActions = const [],
  });

  final _FlightHolder holder;

  /// 把卡片推到首屏之外，用于验证离屏 anchor 兜底。
  final double topPadding;
  final List<Widget> detailActions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Center(
            child: Builder(
              builder: (cardContext) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () {
                      final flight = holder.value = _flightFrom(
                        cardContext,
                        title: '测试漫画',
                        foreground: const ColoredBox(
                          key: _foregroundKey,
                          color: Color(0xFF00FF00),
                        ),
                      );
                      Navigator.of(cardContext).push<void>(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: 'ComicInfoRoute'),
                          builder: (_) => _DetailPage(
                            flight: flight,
                            actions: detailActions,
                          ),
                        ),
                      );
                    },
                    child: Stack(
                      children: [
                        const CoverWidget(
                          key: _cardKey,
                          fileServer: 'https://example.com',
                          path: '/cover.jpg',
                          id: 'comic_1',
                          pictureType: PictureType.cover,
                          from: 'test',
                          width: 120,
                          height: 160,
                        ),
                        const Positioned.fill(
                          child: ColoredBox(
                            key: _foregroundKey,
                            color: Color(0xFF00FF00),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 详情页：封面走 flight.destination，整体由 ComicCoverTransition 承包转场。
class _DetailPage extends StatelessWidget {
  const _DetailPage({required this.flight, this.actions = const []});

  final ComicCoverFlight flight;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ComicCoverTransition(
      flight: flight,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            flight.destination(
              context,
              const SizedBox(
                key: _detailCoverKey,
                width: 120,
                height: 160,
                child: ColoredBox(color: Color(0xFF335577)),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// 深一层业务页面，用于验证压栈后返程飞行立刻失效。
class _DeepPage extends StatelessWidget {
  const _DeepPage({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: Text(label)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Icon(Icons.close),
      ),
    );
  }
}

void main() {
  ComicCoverFlight pushFlight(BuildContext scope) {
    final flight = _flightFrom(scope);
    final navigator = Navigator.of(scope, rootNavigator: true);
    // 透明详情路由排除平台转场颜色影响，只验证封面与真实前景的合成顺序。
    navigator.push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, _, _) => ComicCoverTransition(
          flight: flight,
          child: Align(
            alignment: Alignment.topLeft,
            child: flight.destination(
              context,
              const SizedBox(width: 120, height: 160),
            ),
          ),
        ),
      ),
    );
    return flight;
  }

  Future<int Function(int, int)> readPixels(
    WidgetTester tester,
    GlobalKey boundary,
  ) async {
    final layer =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = await tester.runAsync(() async {
      final image = await layer.toImage();
      try {
        return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      } finally {
        image.dispose();
      }
    });
    int rgba(int x, int y) =>
        pixels!.getUint32((y * layer.size.width.toInt() + x) * 4);
    return rgba;
  }

  Future<void> checkLayers(
    WidgetTester tester, {
    required bool withBar,
    bool switchTab = false,
    bool delayPaint = false,
    bool snapshot = false,
  }) async {
    final boundary = GlobalKey();
    final paused = ValueNotifier(false);
    addTearDown(paused.dispose);
    final controller = SnapshotController();
    addTearDown(controller.dispose);
    final top = withBar ? 430.0 : 360.0;
    final list = Stack(
      fit: StackFit.expand,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: paused,
          builder: (_, hidden, child) =>
              Opacity(opacity: hidden ? 0 : 1, child: child),
          child: ComicCoverSurface(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _ListPage(holder: _FlightHolder(), topPadding: top),
                // 模拟绘制顺序靠后的相邻卡片，飞行封面应越过它。
                Positioned(
                  left: 350,
                  top: top - 15,
                  width: 85,
                  height: 10,
                  child: const ColoredBox(color: Color(0xFF0000FF)),
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          left: 370,
          top: 440,
          width: 40,
          height: 40,
          child: IgnorePointer(
            child: ClipOval(child: ColoredBox(color: Color(0xFFFF0000))),
          ),
        ),
      ],
    );
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    final home = withBar
        ? ValueListenableBuilder<int>(
            valueListenable: index,
            builder: (_, tab, _) => MobileTabScaffold(
              index: tab,
              exitOnBack: false,
              onChanged: (next) => index.value = next,
              items: const [
                CalmNavItem(label: '首页', icon: Icons.home_outlined),
                CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
              ],
              pages: [list, const SizedBox.shrink()],
            ),
          )
        : list;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: _app(
          home: SnapshotWidget(
            mode: SnapshotMode.permissive,
            controller: controller,
            child: home,
          ),
        ),
      ),
    );
    await tester.pump();
    final scope = tester.element(find.byType(_ListPage));
    final original = tester.renderObject(find.byKey(_foregroundKey));
    final navigator = Navigator.of(scope, rootNavigator: true);
    controller.allowSnapshotting = snapshot;
    final flight = pushFlight(scope);
    Future<void> checkFrame({bool landed = false}) async {
      final rgba = await readPixels(tester, boundary);
      if (paused.value) {
        // 原卡片仍可测量但没有绘制，浮层必须继续显示封面。
        expect(flight.sourceBounds?.call(), isNotNull);
        expect(rgba(365, 450) >> 24, lessThan(24));
        expect((rgba(365, 450) >> 16) & 255, greaterThan(230));
        return;
      }
      // 圆内仍是红色，圆角外仍能看到移动的绿色封面，不能按矩形挖空。
      expect(rgba(390, 460), 0xFF0000FF);
      expect(rgba(372, 442), 0x00FF00FF);
      final source = find.byKey(_foregroundKey).first;
      expect(tester.renderObject(source), same(original));
      final moving = tester.getRect(source);
      final y = top.toInt() - 10;
      if (moving.top < y - 3) expect(rgba(380, y), 0x00FF00FF);
      if (landed) {
        expect(moving, flight.start);
      } else {
        expect(moving.left, lessThan(flight.start!.left));
      }
      if (withBar) {
        // 胶囊上沿以内仍由浅色磨砂底栏合成，飞行卡片不应直接盖成绿色。
        expect(moving.contains(const Offset(395, 540)), isTrue);
        expect(rgba(395, 540) >> 24, greaterThan(120));
      }
    }

    await tester.pump();
    // Navigator 在首帧可能暂时将详情设为 offstage，此时原图仍须显示。
    await checkFrame(landed: true);
    await tester.pump(const Duration(milliseconds: 24));
    await checkFrame();
    await tester.pumpAndSettle();
    controller.allowSnapshotting = false;
    await tester.pump();
    if (switchTab) {
      index.value = 1;
      await tester.pumpAndSettle();
    }
    paused.value = delayPaint;
    controller.allowSnapshotting = snapshot;
    navigator.pop();
    await tester.pump();
    if (switchTab) {
      expect(flight.returnInvalidated, isTrue);
      expect(flight.sourceBounds?.call(), isNull);
      await tester.pumpAndSettle();
      return;
    }
    expect(flight.returnInvalidated, isFalse);
    // 详情尚未退场，不能提前交给列表。交接前后各推进一帧。
    await tester.pump(const Duration(milliseconds: 150));
    expect(_sourceOpacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.pump(const Duration(milliseconds: 40));
    await checkFrame();
    if (delayPaint) {
      await tester.pump(const Duration(milliseconds: 60));
      await checkFrame();
      paused.value = false;
      await tester.pump(const Duration(milliseconds: 20));
    }
    // 落地前、结束帧和浮层清理后，原图都必须可见。
    await tester.pump(Duration(milliseconds: delayPaint ? 40 : 120));
    await checkFrame();
    await tester.pump(const Duration(milliseconds: 20));
    await checkFrame(landed: true);
    controller.allowSnapshotting = false;
    await tester.pumpAndSettle();
    await checkFrame(landed: true);
  }

  Future<void> checkTopBars(WidgetTester tester, {required bool swipe}) async {
    final boundary = GlobalKey();
    final scroll = ScrollController(initialScrollOffset: 170);
    addTearDown(scroll.dispose);
    Widget bar(double height, Color color) => SizedBox(
      height: height,
      child: ColoredBox(color: color),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: _app(
          home: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bar(56, const Color(0xFFFF0000)),
              Expanded(
                child: ComicCoverSurface(
                  child: _ListPage(holder: _FlightHolder()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final scope = tester.element(find.byType(_ListPage));
    final flight = _flightFrom(scope);
    final nav = Navigator.of(scope);
    final detail = ComicCoverTransition(
      flight: flight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bar(96, const Color(0xFF0000FF)),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              child: Column(
                children: [
                  Builder(
                    builder: (context) => flight.destination(
                      context,
                      const SizedBox(width: 120, height: 160),
                    ),
                  ),
                  const SizedBox(height: 800),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (swipe) {
      nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => detail,
          allowSnapshotting: false,
        ),
      );
      await tester.pumpAndSettle();
      Future<TestGesture> drag() async {
        final gesture = await tester.startGesture(const Offset(2, 300));
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(120, 0));
        await tester.pump();
        expect(nav.userGestureInProgress, isTrue);
        return gesture;
      }

      Future<void> checkBar() async {
        final preview = find.descendant(
          of: find.byType(ComicCoverTransition),
          matching: find.byType(ComicCoverPreview),
        );
        final rect = tester.getRect(preview);
        final x = rect.center.dx.round();
        expect(rect.contains(Offset(x.toDouble(), 76)), isTrue);
        final pixels = await readPixels(tester, boundary);
        expect(pixels(x, 76), 0x0000FFFF);
      }

      final cancel = await drag();
      await checkBar();
      await cancel.moveBy(const Offset(-60, 0));
      await tester.pump();
      await checkBar();
      await cancel.up();
      await tester.pumpAndSettle();
      expect(nav.canPop(), isTrue);
      expect(flight.returnInvalidated, isFalse);

      final finish = await drag();
      await checkBar();
      await finish.moveBy(const Offset(400, 0));
      await tester.pump();
      await finish.up();
      await tester.pumpAndSettle();
      expect(nav.canPop(), isFalse);
      expect(_sourceOpacity(tester), 1);
      expect(_foregroundCopies(tester), 1);
      return;
    }

    nav.push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        reverseTransitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
        pageBuilder: (_, _, _) => detail,
      ),
    );
    await tester.pumpAndSettle();
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final pixels = await readPixels(tester, boundary);
    expect(pixels(430, 76), 0x0000FFFF);
    expect(pixels(370, 52), 0xFF0000FF);
    expect(pixels(370, 76) >> 24, lessThan(120));
    await tester.pumpAndSettle();
    expect(_sourceOpacity(tester), 1);
  }

  testWidgets('返回横滑时两侧顶栏都在封面上方，露出的列表内容不被误裁', (tester) async {
    await checkTopBars(tester, swipe: false);
  });

  testWidgets(
    '手拖返回时保持顶栏可见，拖回取消后还能再次侧滑退出',
    (tester) => checkTopBars(tester, swipe: true),
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('返回途中滚动嵌套书单，封面不被旧行裁切也不落后一帧', (tester) async {
    final boundary = GlobalKey();
    final vertical = ScrollController(), horizontal = ScrollController();
    addTearDown(vertical.dispose);
    addTearDown(horizontal.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: _app(
          home: ComicCoverSurface(
            child: ListView(
              controller: vertical,
              children: [
                const SizedBox(height: 300),
                SizedBox(
                  height: 180,
                  child: ListView(
                    controller: horizontal,
                    scrollDirection: Axis.horizontal,
                    children: [
                      SizedBox(
                        width: 800,
                        child: _ListPage(holder: _FlightHolder()),
                      ),
                      const SizedBox(width: 800),
                    ],
                  ),
                ),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final scope = tester.element(find.byType(_ListPage));
    pushFlight(scope);
    await tester.pumpAndSettle();
    Navigator.of(scope).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 40));

    Future<void> checkCover() async {
      await tester.pump(const Duration(milliseconds: 16));
      final card = tester.getRect(find.byKey(_cardKey));
      final pixels = await readPixels(tester, boundary);
      final x = card.center.dx.round();
      expect(pixels(x, card.top.round() + 20), 0x00FF00FF);
      expect(pixels(x, card.bottom.round() - 20), 0x00FF00FF);
    }

    vertical.jumpTo(120);
    await checkCover();
    horizontal.jumpTo(150);
    await checkCover();
    horizontal.jumpTo(0);
    vertical.jumpTo(0);
    await checkCover();
    vertical.jumpTo(520);
    await tester.pump(const Duration(milliseconds: 16));
    final pixels = await readPixels(tester, boundary);
    expect(pixels(250, 8), isNot(0x00FF00FF));
    await tester.pumpAndSettle();
    vertical.jumpTo(0);
    await tester.pumpAndSettle();
    expect(_foregroundCopies(tester), 1);
    expect(_sourceOpacity(tester), 1);
  });

  testWidgets('封面跨过横向书单上沿时覆盖栏目标题，左右仍裁切', (tester) async {
    final boundary = GlobalKey();
    const comic = ComicSimplifyEntryInfo(
      title: '测试漫画',
      id: '1',
      fileServer: 'https://example.com',
      path: '/cover.jpg',
      pictureType: PictureType.cover,
      from: 'test',
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: _app(
          home: Scaffold(
            backgroundColor: const Color(0xFFFF0000),
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: 20,
                  top: 396,
                  width: 260,
                  child: ComicCoverSurface(
                    child: ComicFixedSizeHorizontalList(
                      itemWidth: 120,
                      entries: [
                        comic,
                        comic.copyWith(id: '2'),
                        comic.copyWith(id: '3'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final scope = tester.element(find.byType(ComicFixedSizeHorizontalList));
    final navigator = Navigator.of(scope);
    Future<void> checkRow({required bool moving}) async {
      final rgba = await readPixels(tester, boundary);
      // 红底模拟上方标题。横向溢出的第三张卡不能漏到右边。
      expect(rgba(60, 385) == 0xFF0000FF, !moving);
      expect(rgba(300, 450), 0xFF0000FF);
    }

    await checkRow(moving: false);
    pushFlight(scope);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 24));
    await checkRow(moving: true);
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump(const Duration(milliseconds: 40));
    await checkRow(moving: true);
    await tester.pumpAndSettle();
    await checkRow(moving: false);
  });

  testWidgets('从标签页进出外层详情时，圆形前景和悬浮底栏仍正确遮挡封面', (tester) async {
    await checkLayers(tester, withBar: true);
  });

  testWidgets('返回时列表已布局但尚未绘制，封面持续可见直到原卡片接手', (tester) async {
    await checkLayers(tester, withBar: false, delayPaint: true);
  });

  testWidgets('页面启用快照时原卡片仍能实时绘制并落回悬浮底栏下方', (tester) async {
    await checkLayers(tester, withBar: true, snapshot: true);
  });

  testWidgets('详情页下方的标签已切换时，不飞回被隐藏的卡片', (tester) async {
    await checkLayers(tester, withBar: true, switchTab: true);
  });

  testWidgets('普通进出详情页时封面飞回原卡片', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: _ListPage(
          holder: holder,
          detailActions: [_popAction('pop_detail')],
        ),
      ),
    );
    await tester.pump();

    expect(_sourceOpacity(tester), 1);
    final baseline = _foregroundCopies(tester);
    expect(baseline, 1);

    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();

    final flight = holder.value!;
    expect(flight.sourceRoute, isNotNull);
    expect(flight.returnInvalidated, isFalse);
    // 入场动画结束后飞行卡片收起，源卡片在详情页期间保持隐藏。
    expect(_foregroundCopies(tester), baseline);
    expect(_sourceOpacity(tester), 0);

    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    // 刚开始退栈，尚未进入靠近列表的交接区间。
    expect(flight.returnInvalidated, isFalse);
    expect(_foregroundCopies(tester), baseline + 1);
    expect(_detailCoverOpacity(tester), 0);
    expect(_sourceOpacity(tester), 0);

    await tester.pumpAndSettle();
    expect(flight.returnInvalidated, isFalse);
    expect(_sourceOpacity(tester), 1);
    expect(_foregroundCopies(tester), baseline);
  });

  testWidgets('未注册观测器时进出详情页仍不抛错', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: _ListPage(
          holder: holder,
          detailActions: [_popAction('pop_detail')],
        ),
        observers: const <NavigatorObserver>[],
      ),
    );
    await tester.pump();
    final baseline = _foregroundCopies(tester);

    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();
    final flight = holder.value!;
    expect(flight.returnInvalidated, isFalse);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    // 没有观测器时退回按坐标推演的旧路径：返程照常飞回。
    expect(_foregroundCopies(tester), baseline + 1);

    await tester.pumpAndSettle();
    expect(_sourceOpacity(tester), 1);
  });

  testWidgets('详情页内弹窗与封面大图不影响返程飞行', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: _ListPage(
          holder: holder,
          detailActions: [
            _action(
              'open_dialog',
              (context) => showDialog<void>(
                context: context,
                builder: (_) => const AlertDialog(title: Text('弹窗')),
              ),
            ),
            _action(
              'open_image',
              (context) => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  settings: const RouteSettings(name: 'FullRouteImageRoute'),
                  builder: (_) => const _DeepPage(label: 'image_preview'),
                ),
              ),
            ),
            _popAction('pop_detail'),
          ],
        ),
      ),
    );
    await tester.pump();
    final baseline = _foregroundCopies(tester);

    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();
    final flight = holder.value!;

    await tester.tap(find.text('open_dialog'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(flight.returnInvalidated, isFalse);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(flight.returnInvalidated, isFalse);

    // 封面大图是放行的预览页，看完关掉还能飞回列表。
    await tester.tap(find.text('open_image'));
    await tester.pumpAndSettle();
    expect(find.text('image_preview'), findsOneWidget);
    expect(flight.returnInvalidated, isFalse);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(flight.returnInvalidated, isFalse);

    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(_foregroundCopies(tester), baseline + 1);
    expect(_detailCoverOpacity(tester), 0);
  });

  Future<List<_FlightHolder>> openChain(WidgetTester tester) async {
    final holders = List.generate(3, (_) => _FlightHolder());
    Widget card(int i) => _ListPage(
      holder: holders[i],
      detailActions: [
        if (i + 1 < holders.length) SizedBox(height: 200, child: card(i + 1)),
      ],
    );
    await tester.pumpWidget(_app(home: card(0)));
    for (var i = 0; i < holders.length; i++) {
      await tester.tap(find.byKey(_cardKey));
      await tester.pumpAndSettle();
    }
    return holders;
  }

  testWidgets('连续打开推荐后逐层返回，快速连退也保留每层的封面动画', (tester) async {
    final holders = await openChain(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    for (final holder in holders.reversed) {
      final flight = holder.value!;
      nav.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(flight.returnInvalidated, isFalse);
      expect(flight.sourceBounds?.call(), isNotNull);
      final detail = find.byWidgetPredicate(
        (w) => w is _DetailPage && identical(w.flight, flight),
      );
      final cover = find.descendant(
        of: detail,
        matching: find.byKey(_detailCoverKey),
      );
      final opacity = find.ancestor(of: cover, matching: find.byType(Opacity));
      expect(tester.widget<Opacity>(opacity.first).opacity, 0);
      // 第一层完整退场，下一层还在移动时就再次返回。
      if (holder == holders.last) await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    expect(_foregroundCopies(tester), 1);
    expect(_sourceOpacity(tester), 1);
  });

  testWidgets('从推荐详情一次退回列表，不补播中间详情的返回动画', (tester) async {
    final holders = await openChain(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    for (final holder in holders) {
      expect(holder.value!.returnInvalidated, isTrue);
    }
    expect(_sourceOpacity(tester), 1);
  });

  testWidgets('详情页压入业务页面后立即吊销返程飞行', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: _ListPage(
          holder: holder,
          detailActions: [
            _action(
              'open_read',
              (context) => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  settings: const RouteSettings(name: 'ComicReadRoute'),
                  builder: (_) => const _DeepPage(label: 'reader'),
                ),
              ),
            ),
            _popAction('pop_detail'),
          ],
        ),
      ),
    );
    await tester.pump();
    final baseline = _foregroundCopies(tester);

    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();
    final flight = holder.value!;
    expect(flight.returnInvalidated, isFalse);
    expect(_sourceOpacity(tester), 0);

    await tester.tap(find.text('open_read'));
    await tester.pump();
    await tester.pump();

    // 深层页面压入的当帧就吊销返程，源卡片立刻恢复可见。
    expect(flight.returnInvalidated, isTrue);
    expect(flight.sourceBounds?.call(), isNull);
    expect(_sourceOpacity(tester), 1);

    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    // 回到详情页后封面已不再让位，退回列表只剩普通退场动画。
    expect(_detailCoverOpacity(tester), 1);
    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(_foregroundCopies(tester), baseline);
    expect(_detailCoverOpacity(tester), 1);

    await tester.pumpAndSettle();
    expect(_sourceOpacity(tester), 1);
  });

  testWidgets('popUntil 跨层退栈时不再飞回被摘除的来源页', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'SearchResultRoute'),
                    builder: (_) => _ListPage(
                      holder: holder,
                      detailActions: [
                        _action(
                          'pop_to_root',
                          (context) =>
                              Navigator.of(context).popUntil((r) => r.isFirst),
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('open_search'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('open_search'));
    await tester.pumpAndSettle();
    final baseline = _foregroundCopies(tester);

    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();
    final flight = holder.value!;
    expect(flight.sourceRoute, isNotNull);
    expect(flight.returnInvalidated, isFalse);

    await tester.tap(find.text('pop_to_root'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // 中间层被一次摘掉：返程吊销，详情封面保持可见，不再飞回。
    expect(flight.returnInvalidated, isTrue);
    expect(_detailCoverOpacity(tester), 1);
    expect(_foregroundCopies(tester), baseline);

    await tester.pumpAndSettle();
    expect(find.text('open_search'), findsOneWidget);
  });

  testWidgets('来源路由失效后即使有离屏 anchor 也不返回坐标', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'SearchResultRoute'),
                    builder: (_) => _ListPage(holder: holder, topPadding: 900),
                  ),
                ),
                child: const Text('open_search'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('open_search'));
    await tester.pumpAndSettle();

    // 卡片被推到首屏之外：有起点，但没有实际测量值可用。
    final scope = tester.element(
      find
          .ancestor(
            of: find.byKey(_cardKey, skipOffstage: false),
            matching: find.byType(Builder, skipOffstage: false),
          )
          .first,
    );
    final flight = holder.value = _flightFrom(scope, title: '离屏卡片');
    expect(flight.canFly, isTrue);
    expect(flight.sourceRoute, isNotNull);
    expect(flight.sourceBounds?.call(), isNotNull);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    // 来源页已经不在栈里：即便锚点还能推算，也不再返回目标坐标。
    expect(flight.sourceRoute!.isActive, isFalse);
    expect(flight.sourceBounds?.call(), isNull);
  });

  testWidgets('来源路由被移除时立即吊销返程飞行', (tester) async {
    final holder = _FlightHolder();
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'SearchResultRoute'),
                    builder: (_) => _ListPage(
                      holder: holder,
                      detailActions: [
                        _action(
                          'remove_source',
                          (context) =>
                              Navigator.of(context)
                                  .removeRoute(holder.value!.sourceRoute!),
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('open_search'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('open_search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();

    final flight = holder.value!;
    expect(flight.returnInvalidated, isFalse);

    await tester.tap(find.text('remove_source'));
    await tester.pump();
    await tester.pump();

    expect(flight.returnInvalidated, isTrue);
    expect(flight.sourceBounds?.call(), isNull);
  });

  testWidgets('吊销返程后即便仍能推算出坐标也不再绘制飞行卡片', (tester) async {
    // 手工坐标的转场：sourceBounds 始终有值，用来单独验证吊销后的收尾逻辑。
    const bounds = Rect.fromLTWH(40, 40, 120, 160);
    late ModalRoute<dynamic> homeRoute;
    late ComicCoverFlight flight;

    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) {
            homeRoute = ModalRoute.of(context)!;
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    flight = ComicCoverFlight(
                      title: '手动坐标',
                      start: bounds,
                      sourceRoute: homeRoute,
                      sourceBounds: () => bounds,
                    );
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        settings: const RouteSettings(name: 'ComicInfoRoute'),
                        builder: (_) => _DetailPage(
                          flight: flight,
                          actions: [_popAction('pop_detail')],
                        ),
                      ),
                    );
                  },
                  child: const Text('open_detail'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    // 对照组：返程有效时飞行卡片照常绘制，详情封面让位。
    await tester.tap(find.text('open_detail'));
    await tester.pumpAndSettle();
    expect(flight.returnInvalidated, isFalse);
    expect(_foregroundCopies(tester), 0);

    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(_foregroundCopies(tester), 1);
    expect(_detailCoverOpacity(tester), 0);
    await tester.pumpAndSettle();

    // 吊销后：坐标照旧能算，但不再绘制飞行卡片，封面交给普通退场动画。
    await tester.tap(find.text('open_detail'));
    await tester.pumpAndSettle();
    expect(flight.returnInvalidated, isFalse);
    flight.invalidateReturn();
    expect(flight.returnInvalidated, isTrue);

    await tester.tap(find.text('pop_detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(flight.sourceBounds?.call(), isNotNull);
    expect(_foregroundCopies(tester), 0);
    expect(_detailCoverOpacity(tester), 1);
  });
}
