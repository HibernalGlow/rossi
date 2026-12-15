import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  test(
    'older file-manager settings default to an empty customizable surface',
    () {
      final restored = FileManagerSettingState.fromJson(const {});

      expect(restored.actionSurfaceJson, isEmpty);
    },
  );

  test('action placement survives file-manager settings serialization', () {
    const config = VenireTopWorkspaceConfig(
      actions: [
        VenireTopWorkspaceItemRule(
          id: 'breadcrumbs',
          placement: VenireTopWorkspaceItemPlacement.overflow,
        ),
        VenireTopWorkspaceItemRule(
          id: 'sort',
          placement: VenireTopWorkspaceItemPlacement.hidden,
        ),
      ],
    );
    final initial = FileManagerSettingState(
      actionSurfaceJson: config.toJsonString(),
    );
    final encoded = jsonEncode(initial.toJson());
    final restored = FileManagerSettingState.fromJson(
      jsonDecode(encoded) as Map<String, dynamic>,
    );

    expect(
      VenireTopWorkspaceConfig.tryParseJsonString(restored.actionSurfaceJson),
      config,
    );
  });

  test('invalid saved action JSON falls back to defaults', () {
    final restored = FileManagerSettingState(actionSurfaceJson: '{not-json');

    expect(
      VenireTopWorkspaceConfig.tryParseJsonString(restored.actionSurfaceJson),
      VenireTopWorkspaceConfig.defaults,
    );
  });
}
