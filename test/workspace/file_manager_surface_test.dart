import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_card.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_surface.dart';

void main() {
  testWidgets(
    'lazy native selection never mounts the directory session underneath',
    (tester) async {
      final settings = GlobalSettingCubit();
      addTearDown(settings.close);
      final ready = Completer<bool>();
      var probes = 0;
      String? location;
      late ValueChanged<String> navigate;
      final bridge = VenireHostBridge(
        targets: const [],
        activeModuleId: 'rossi',
        onSwitchModule: (_) {},
        isDarkMode: false,
        onToggleThemeMode: () {},
        presets: const [],
        onSelectPreset: (_) {},
        isSkwirFileViewAvailable: () {
          probes++;
          return ready.future;
        },
        buildSkwirFileView:
            ({
              required initialPath,
              required penetrationEnabled,
              required onOpenEntry,
              required onLocationChanged,
              required onFailed,
              required onClose,
            }) {
              location = initialPath;
              navigate = onLocationChanged;
              return const SizedBox(key: ValueKey('native'));
            },
      );
      Future<void> pump(bool visible) => tester.pumpWidget(
        BlocProvider.value(
          value: settings,
          child: VenireWorkspaceScope(
            bridge: bridge,
            child: TickerMode(
              enabled: visible,
              child: FileManagerSurface(
                chrome: WorkspaceCardChrome(
                  expanded: true,
                  standalone: true,
                  onToggle: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await pump(false);
      expect(probes, 0);
      await pump(true);
      expect(probes, 1);
      expect(find.byType(FileManagerCard), findsNothing);
      ready.complete(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('native')), findsOneWidget);
      navigate('/comics');
      await pump(false);
      expect(find.byKey(const ValueKey('native')), findsNothing);
      await pump(true);
      expect(location, '/comics');
      expect(probes, 1);
      expect(find.byType(FileManagerCard), findsNothing);
    },
  );
}
