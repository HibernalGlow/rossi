import 'dart:ui' show Size;


import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/comic_read/controller/reader_orientation_controller.dart';

void main() {
  const phone = Size(400, 890);
  const tablet = Size(800, 1200);
  const landscape = [
    'DeviceOrientation.landscapeLeft',
    'DeviceOrientation.landscapeRight',
  ];
  const mobilePlatforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  late List<List<String>> requests;

  void configureView(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  setUp(() {
    requests = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            requests.add(List<String>.from(call.arguments as List));
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('关闭手动横屏及退出阅读器都恢复系统方向', (tester) async {
    configureView(tester, phone);
    final controller = ReaderOrientationController();

    await controller.setLandscape(false);
    await controller.setLandscape(true);
    await controller.setLandscape(false);
    await controller.setLandscape(true);
    await controller.restoreSystemOrientation();

    expect(requests, [[], landscape, [], landscape, []]);
  }, variant: mobilePlatforms);

  testWidgets('旧阅读器退出时不能覆盖新阅读器的方向', (tester) async {
    configureView(tester, phone);
    final previous = ReaderOrientationController();
    final pendingLandscape = previous.setLandscape(true);
    final current = ReaderOrientationController();
    final pendingSystem = current.setLandscape(false);

    await previous.restoreSystemOrientation();
    await Future.wait([pendingLandscape, pendingSystem]);
    expect(requests, [landscape, []]);
    await current.restoreSystemOrientation();
  }, variant: mobilePlatforms);

  testWidgets('平板不强制更改方向', (tester) async {
    configureView(tester, tablet);
    final controller = ReaderOrientationController();
    await controller.setLandscape(true);
    await controller.restoreSystemOrientation();
    expect(requests, isEmpty);
  }, variant: mobilePlatforms);
}
