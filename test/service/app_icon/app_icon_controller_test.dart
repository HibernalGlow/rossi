// 系统图标与应用内图标是两条独立线：这里守「互不串台」与「不支持/嵌入态不改状态」。
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/app_icon/app_icon_controller.dart';

class _FakeBridge implements AppIconPlatformBridge {
  _FakeBridge({this.supported = true});

  final bool supported;
  RossiAppIconStyle active = RossiAppIconStyle.wolf;
  int setCalls = 0;
  bool failNext = false;

  @override
  Future<SystemAppIconStatus> getStatus() async => SystemAppIconStatus(
    supported: supported,
    activeIcon: active,
  );

  @override
  Future<SystemAppIconApplyResult> setSystemIcon(
    RossiAppIconStyle style,
  ) async {
    setCalls++;
    if (failNext) {
      failNext = false;
      return SystemAppIconApplyResult(
        applied: false,
        activeIcon: active,
        message: 'boom',
      );
    }
    active = style;
    return SystemAppIconApplyResult(applied: true, activeIcon: style);
  }
}

void main() {
  tearDown(() {
    AppIconController.instance.debugResetForTest();
  });

  test('默认「系统 = 小狼、应用内 = 跟随系统」，应用内实际取系统值', () {
    AppIconController.instance.debugResetForTest();
    final c = AppIconController.instance;

    expect(c.systemIcon, RossiAppIconStyle.wolf);
    expect(c.internalIconMode, RossiInternalIconMode.followSystem);
    expect(c.effectiveInternalIcon, RossiAppIconStyle.wolf);
  });

  test('应用内图标可单独固定，不影响系统图标', () {
    AppIconController.instance.debugResetForTest();
    final c = AppIconController.instance;

    c.setInternalIconMode(RossiInternalIconMode.expressive);

    expect(c.effectiveInternalIcon, RossiAppIconStyle.expressive);
    expect(c.systemIcon, RossiAppIconStyle.wolf);
  });

  test('系统图标切换成功后，跟随系统的应用内图标同步跟着变', () async {
    final bridge = _FakeBridge();
    AppIconController.instance.debugResetForTest(bridge: bridge);
    final c = AppIconController.instance;
    var notified = 0;
    c.onSystemIconChanged = (_) => notified++;

    final result = await c.setSystemIcon(RossiAppIconStyle.expressive);

    expect(result.applied, isTrue);
    expect(c.systemIcon, RossiAppIconStyle.expressive);
    expect(c.effectiveInternalIcon, RossiAppIconStyle.expressive);
    expect(notified, 1);
  });

  test('原生侧失败时状态与回调都不动', () async {
    final bridge = _FakeBridge()..failNext = true;
    AppIconController.instance.debugResetForTest(bridge: bridge);
    final c = AppIconController.instance;
    var notified = 0;
    c.onSystemIconChanged = (_) => notified++;

    final result = await c.setSystemIcon(RossiAppIconStyle.expressive);

    expect(result.applied, isFalse);
    expect(result.message, 'boom');
    expect(c.systemIcon, RossiAppIconStyle.wolf);
    expect(notified, 0);
  });

  test('平台不支持时既不调桥接也不改状态', () async {
    final bridge = _FakeBridge(supported: false);
    AppIconController.instance.debugResetForTest(
      bridge: bridge,
      systemIconSupported: false,
    );
    final c = AppIconController.instance;

    expect(c.canChangeSystemIcon, isFalse);
    final result = await c.setSystemIcon(RossiAppIconStyle.expressive);

    expect(result.applied, isFalse);
    expect(result.message, 'unsupported');
    expect(bridge.setCalls, 0);
    expect(c.systemIcon, RossiAppIconStyle.wolf);
  });

  test('嵌入 Venire 时宿主拥有系统图标，只放行应用内图标', () async {
    final bridge = _FakeBridge();
    AppIconController.instance.debugResetForTest(
      bridge: bridge,
      embeddedInVenire: true,
      systemIconSupported: false,
    );
    final c = AppIconController.instance;

    expect(c.canChangeSystemIcon, isFalse);
    final result = await c.setSystemIcon(RossiAppIconStyle.expressive);
    expect(result.applied, isFalse);
    expect(result.message, 'embedded');
    expect(bridge.setCalls, 0);

    c.setInternalIconMode(RossiInternalIconMode.expressive);
    expect(c.effectiveInternalIcon, RossiAppIconStyle.expressive);
  });

  test('未知持久化键回落到默认值而不是抛异常', () {
    expect(RossiAppIconStyle.fromKey('nope'), RossiAppIconStyle.wolf);
    expect(RossiAppIconStyle.fromKey(null), RossiAppIconStyle.wolf);
    expect(
      RossiInternalIconMode.fromKey('nope'),
      RossiInternalIconMode.followSystem,
    );
    expect(
      RossiInternalIconMode.fromKey('expressive'),
      RossiInternalIconMode.expressive,
    );
  });
}
