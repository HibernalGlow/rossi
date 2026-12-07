import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/workspace_layout_setting_page.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/service/workspace_layout_bridge.dart';

class _InMemorySettings extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

void main() {
  testWidgets(
    'phone layout switch changes the route opened by Enter Workspace',
    (tester) async {
      tester.view.physicalSize = const Size(560, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = _InMemorySettings();
      final workspace = WorkspaceCubit();
      // The settings route is the subject; use short lane names so the
      // unrelated Kanban legend fits even with Flutter's wide Ahem test font.
      final layout = workspace.state.layout;
      workspace.restore(
        workspace.snapshot.copyWith(
          layout: layout.copyWith(
            lanes: {
              for (final (i, id) in layout.laneOrder.indexed)
                id: layout.lanes[id]!.copyWith(title: '${i + 1}'),
            },
          ),
        ),
      );
      WorkspaceLayoutBridge.instance.attach(workspace);
      addTearDown(() async {
        WorkspaceLayoutBridge.instance.detach(workspace);
        await workspace.close();
        await settings.close();
      });
      final router = RootStackRouter.build(
        routes: [
          NamedRouteDef(
            name: 'LayoutTestRoute',
            path: '/',
            builder: (_, _) => const WorkspaceLayoutSettingPage(),
          ),
          for (final (name, path) in [
            (WorkspaceMobileHomeRoute.name, '/mobile'),
            (BreezeWorkspaceRoute.name, '/desktop'),
          ])
            NamedRouteDef(
              name: name,
              path: path,
              builder: (_, _) => Scaffold(body: Text(name)),
            ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: BlocProvider<GlobalSettingCubit>.value(
            value: settings,
            child: MaterialApp.router(routerConfig: router.config()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final enter = find.text(t.settings.enterWorkspace).hitTestable();
      final toggle = find
          .text(t.settings.workspaceMobileDesktopHost)
          .hitTestable();

      Future<void> checkRoute(String name) async {
        await tester.tap(enter);
        await tester.pumpAndSettle();
        expect(router.current.name, name);
        router.maybePop();
        await tester.pumpAndSettle();
      }

      await checkRoute(WorkspaceMobileHomeRoute.name);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(settings.state.workspaceMobileHostsDesktop, isTrue);
      await checkRoute(BreezeWorkspaceRoute.name);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(settings.state.workspaceMobileHostsDesktop, isFalse);
      await checkRoute(WorkspaceMobileHomeRoute.name);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
