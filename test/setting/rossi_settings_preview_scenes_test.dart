import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/page/setting/common/rossi_settings_control_stage.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';

void main() {
  const scenePageIds = <String>[
    'appearance',
    'toast',
    'notify',
    'contextMenu',
    'reader',
    'eink',
    'files',
    'bookshelf',
    'storage',
    'permissions',
    'sync',
    'backup',
    'workspace',
    'swimlane_panel',
    'network',
    'behavior',
    'performance',
    'debug',
    'about',
    'upscale',
    'ocr',
    'venireWorkspace',
  ];

  const panels = <RossiStagePanel>[
    (
      id: 'test.first',
      icon: Icons.tune_rounded,
      title: 'Primary settings',
      value: 'Mode · Size',
      child: ListTile(title: Text('Primary settings')),
    ),
    (
      id: 'test.second',
      icon: Icons.palette_rounded,
      title: 'Appearance settings',
      value: 'Color · Contrast',
      child: ListTile(title: Text('Appearance settings')),
    ),
    (
      id: 'test.third',
      icon: Icons.settings_rounded,
      title: 'Advanced settings',
      value: 'Enabled · Threshold',
      child: ListTile(title: Text('Advanced settings')),
    ),
  ];

  test('自动舞台摘要取自现有设置行，编辑器仍引用原始分组', () {
    final form = SettingGroup(
      sectionId: 'appearance.display',
      title: 'Display',
      icon: null,
      children: const [
        ListTile(title: Text('Theme mode')),
        ListTile(title: Text('Dynamic color')),
        ListTile(title: Text('Language')),
      ],
    );
    final extracted = RossiSettingsAutoStageExtractor.extract(
      'appearance',
      Column(children: [form]),
    );

    expect(extracted, isNotNull);
    expect(extracted!.panels, hasLength(1));
    expect(extracted.panels.single.value, 'Theme mode · Dynamic color');
    expect(identical(extracted.panels.single.child, form), isTrue);
  });

  testWidgets('所有 Rossi 可嵌入设置分区都有场景与设置组连线锚点', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final pageId in scenePageIds) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final preview = buildRossiLivePreviewForPage(
                  context,
                  pageId: pageId,
                  panels: panels,
                );
                return SingleChildScrollView(
                  child: RossiSettingsControlStage(
                    name: pageId,
                    panels: panels,
                    preview: preview,
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(VenireSettingsLivePreview),
        findsOneWidget,
        reason: 'Missing live settings stage for $pageId',
      );
      expect(
        find.byType(VenirePreviewTarget),
        findsAtLeastNWidgets(3),
        reason: 'Missing per-group preview anchors for $pageId',
      );
      expect(
        tester.takeException(),
        isNull,
        reason: 'Layout failed for $pageId',
      );
    }
  });
}
