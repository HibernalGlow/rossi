import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/page/comic_read/method/webtoon_scroll_physics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalPreferenceStore> loadWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    LocalPreferenceStore.resetForTest();
    return LocalPreferenceStore.ensureLoaded();
  }

  test('normalizeWebtoonScrollSpeedPercent 将百分比限制在 10-100', () {
    expect(normalizeWebtoonScrollSpeedPercent(-5), 10);
    expect(normalizeWebtoonScrollSpeedPercent(0), 10);
    expect(normalizeWebtoonScrollSpeedPercent(10), 10);
    expect(normalizeWebtoonScrollSpeedPercent(50), 50);
    expect(normalizeWebtoonScrollSpeedPercent(100), 100);
    expect(normalizeWebtoonScrollSpeedPercent(150), 100);
  });

  test('旧键迁移后读取条漫滑动限速配置并归一化非法值', () async {
    final cubit = await loadWith(<String, Object>{
      'webtoon_scroll_limit_enabled': true,
      'webtoon_scroll_speed_percent': 999,
    });

    expect(cubit.state.webtoon.limitEnabled, isTrue);
    expect(cubit.state.webtoon.speedPercent, 100);
  });

  test('setWebtoonScroll 同步更新状态与统一 JSON 存储', () async {
    final cubit = await loadWith(<String, Object>{});

    await cubit.setWebtoonScroll(limitEnabled: true, speedPercent: 35);
    expect(cubit.state.webtoon.limitEnabled, isTrue);
    expect(cubit.state.webtoon.speedPercent, 35);

    await cubit.setWebtoonScroll(limitEnabled: false);
    expect(cubit.state.webtoon.limitEnabled, isFalse);
    expect(cubit.state.webtoon.speedPercent, 35);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('webtoon_scroll_limit_enabled'), isFalse);
    expect(prefs.containsKey('webtoon_scroll_speed_percent'), isFalse);

    // 重新冷启动能读回同样的值。
    LocalPreferenceStore.resetForTest();
    final reloaded = await LocalPreferenceStore.ensureLoaded();
    expect(reloaded.state.webtoon.limitEnabled, isFalse);
    expect(reloaded.state.webtoon.speedPercent, 35);
  });

  test('WebtoonDampedScrollPhysics 关闭惯性叠加并限制最大速度与滑行距离', () {
    const parentPhysics = BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
    const damped50 = WebtoonDampedScrollPhysics(
      speedPercent: 50,
      parent: parentPhysics,
    );
    const damped20 = WebtoonDampedScrollPhysics(
      speedPercent: 20,
      parent: parentPhysics,
    );

    expect(damped50.carriedMomentum(3000.0), 0.0);
    expect(damped50.maxFlingVelocity, lessThan(kMaxFlingVelocity));
    expect(damped20.maxFlingVelocity, lessThan(damped50.maxFlingVelocity));
    expect(damped50.shouldUpdate(damped20), isTrue);
    expect(
      damped50.shouldUpdate(
        const WebtoonDampedScrollPhysics(
          speedPercent: 50,
          parent: parentPhysics,
        ),
      ),
      isFalse,
    );

    final metrics = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 10000,
      pixels: 1000,
      viewportDimension: 800,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 3.0,
    );

    final baseSim = parentPhysics.createBallisticSimulation(metrics, 2500.0)!;
    final sim50 = damped50.createBallisticSimulation(metrics, 2500.0)!;
    final sim20 = damped20.createBallisticSimulation(metrics, 2500.0)!;

    expect(sim50.x(2.0) - 1000, lessThan(baseSim.x(2.0) - 1000));
    expect(sim20.x(2.0) - 1000, lessThan(sim50.x(2.0) - 1000));

    // 越界回弹交还给父级物理处理。
    final overscrollMetrics = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 10000,
      pixels: -50,
      viewportDimension: 800,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 3.0,
    );
    final baseRebound = parentPhysics.createBallisticSimulation(
      overscrollMetrics,
      0.0,
    )!;
    final dampedRebound = damped20.createBallisticSimulation(
      overscrollMetrics,
      0.0,
    )!;
    expect(dampedRebound.x(0.05), closeTo(baseRebound.x(0.05), 0.001));
  });

  testWidgets('在 EasyRefresh 列表中开启限速后同样距离的轻划滑行更短', (tester) async {
    Future<double> measureFlingOffset({required bool limitEnabled}) async {
      final controller = ScrollController();
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(limitEnabled),
          home: Scaffold(
            body: EasyRefresh.builder(
              onRefresh: () async {},
              onLoad: () async {},
              childBuilder: (context, physics) {
                final effectivePhysics = limitEnabled
                    ? WebtoonDampedScrollPhysics(
                        speedPercent: 40,
                        parent: physics,
                      )
                    : physics;
                return ListView.builder(
                  controller: controller,
                  physics: effectivePhysics,
                  itemExtent: 300,
                  itemCount: 40,
                  itemBuilder: (_, index) =>
                      SizedBox(height: 300, child: Text('Page $index')),
                );
              },
            ),
          ),
        ),
      );

      await tester.fling(find.byType(ListView), const Offset(0, -300), 2500);
      await tester.pumpAndSettle();
      final offset = controller.offset;
      controller.dispose();
      return offset;
    }

    final unlimitedOffset = await measureFlingOffset(limitEnabled: false);
    final limitedOffset = await measureFlingOffset(limitEnabled: true);

    expect(unlimitedOffset, greaterThan(limitedOffset));
    expect(limitedOffset, greaterThan(0));
  });
}
