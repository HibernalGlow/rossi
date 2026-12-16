import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// 平台抽象是 Web 适配的地基：所有业务代码都用 [BreezePlatform] 判断平台，
/// 避免在 Web 上被浏览器 UA 或 `flutter_test` 的 target-platform 覆盖误判。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('单测跑在 VM 上：isWeb 为 false', () {
    expect(isWeb, isFalse);
    expect(kIsWeb, isFalse);
  });

  test('平台 getter 跟随真实操作系统，与 dart:io 的 Platform 一致', () {
    // 这是关键回归点：判定依据必须是进程真实 OS，而不是 defaultTargetPlatform。
    expect(BreezePlatform.isAndroid, Platform.isAndroid);
    expect(BreezePlatform.isIOS, Platform.isIOS);
    expect(BreezePlatform.isWindows, Platform.isWindows);
    expect(BreezePlatform.isMacOS, Platform.isMacOS);
    expect(BreezePlatform.isLinux, Platform.isLinux);
    expect(BreezePlatform.isFuchsia, Platform.isFuchsia);
  });

  test('flutter_test 会覆盖 defaultTargetPlatform，但不影响平台判定', () {
    // flutter_test 默认把 target platform 报成 android；真实 OS 并不是。
    // 如果这里相等，说明 flutter_test 行为变了，下面的断言仍然成立。
    final overriddenToAndroid =
        defaultTargetPlatform == TargetPlatform.android && !Platform.isAndroid;
    expect(
      BreezePlatform.isAndroid,
      Platform.isAndroid,
      reason: '平台判定不能被 target-platform 覆盖带偏（overridden=$overriddenToAndroid）',
    );
  });

  test('各平台 getter 最多命中一个', () {
    final flags = <bool>[
      BreezePlatform.isAndroid,
      BreezePlatform.isIOS,
      BreezePlatform.isWindows,
      BreezePlatform.isMacOS,
      BreezePlatform.isLinux,
      BreezePlatform.isFuchsia,
    ];
    expect(flags.where((value) => value).length, lessThanOrEqualTo(1));
  });

  test('isMobile / isDesktop 由基础 getter 组合而来', () {
    expect(
      BreezePlatform.isMobile,
      BreezePlatform.isAndroid || BreezePlatform.isIOS,
    );
    expect(
      BreezePlatform.isDesktop,
      BreezePlatform.isWindows ||
          BreezePlatform.isMacOS ||
          BreezePlatform.isLinux,
    );
    // 桌面专属能力与 isDesktop 同值，Web 上为 false。
    expect(BreezePlatform.isDesktopWebSafe, BreezePlatform.isDesktop);
  });

  test('系统信息转发 dart:io 的 Platform', () {
    expect(BreezePlatform.operatingSystem, Platform.operatingSystem);
    expect(
      BreezePlatform.operatingSystemVersion,
      Platform.operatingSystemVersion,
    );
    expect(BreezePlatform.numberOfProcessors, Platform.numberOfProcessors);
    expect(BreezePlatform.pathSeparator, Platform.pathSeparator);
    expect(BreezePlatform.resolvedExecutable, Platform.resolvedExecutable);
    expect(BreezePlatform.environment['PATH'], Platform.environment['PATH']);
  });

  test('isOhos 只在 Flutter OH fork 上为真', () {
    expect(BreezePlatform.isOhos, Platform.operatingSystem == 'ohos');
    expect(BreezePlatform.isOhos && BreezePlatform.isDesktop, isFalse);
  });
}
