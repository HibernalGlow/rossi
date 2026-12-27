import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/service/file_manager_tab_bridge.dart';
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
              required locale,
              required penetrationEnabled,
              required openFolderInNewTab,
              required onOptionsChanged,
              required onToggleFavorite,
              required onTabOpenerChanged,
              required onOpenEntry,
              required onLocationChanged,
              required onFailed,
              required onClose,
            }) {
              location = initialPath;
              navigate = onLocationChanged;
              return _NativeProbe(
                key: const ValueKey('native'),
                bind: onTabOpenerChanged,
              );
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
      final session = tester.state(find.byType(_NativeProbe));
      final tabs = FileManagerTabBridge.instance;
      expect(tabs.isAttached, isTrue);
      navigate('query:ext:txt in:/docs');
      await pump(false);
      expect(find.byKey(const ValueKey('native')), findsNothing);
      expect(tabs.isAttached, isFalse);
      expect(session.mounted, isTrue);
      await pump(true);
      expect(tester.state(find.byType(_NativeProbe)), same(session));
      expect(tabs.isAttached, isTrue);
      expect(location, 'query:ext:txt in:/docs');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tabs.isAttached, isFalse);
      expect(session.mounted, isFalse);
      expect(probes, 1);
      expect(find.byType(FileManagerCard), findsNothing);
    },
  );
}

class _NativeProbe extends StatefulWidget {
  const _NativeProbe({super.key, required this.bind});
  final ValueChanged<Future<bool> Function(String path)?> bind;

  @override
  State<_NativeProbe> createState() => _NativeProbeState();
}

class _NativeProbeState extends State<_NativeProbe> {
  @override
  void initState() {
    super.initState();
    widget.bind((_) async => true);
  }

  @override
  void dispose() {
    widget.bind(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
