import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/sync/settings_sync_payload.dart';
import 'package:zephyr/workspace/breeze_workspace_page.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/model/workspace_layout_snapshot.dart';
import 'package:zephyr/workspace/model/workspace_mode.dart';
import 'package:zephyr/workspace/service/workspace_layout_store.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_column.dart';
import 'package:zephyr/workspace/widgets/swimlane/paged_swimlane_viewport.dart';
import 'package:zephyr/workspace/widgets/swimlane/two_finger_lane_swipe.dart';

Finder _lane(String id) => find.byWidgetPredicate(
  (widget) => widget is SwimlaneColumn && widget.laneId == id,
);

Future<void> _twoFingerMove(
  WidgetTester tester,
  Offset first,
  Offset second, {
  bool cancel = false,
  bool thirdFinger = false,
}) async {
  final a = await tester.startGesture(const Offset(170, 225));
  final b = await tester.startGesture(const Offset(220, 295));
  final c = thirdFinger
      ? await tester.startGesture(const Offset(270, 320))
      : null;
  for (var i = 0; i < 4; i++) {
    await a.moveBy(first / 4);
    await b.moveBy(second / 4);
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (cancel) {
    await a.cancel();
  } else {
    await a.up();
  }
  await b.up();
  await c?.up();
  await tester.pumpAndSettle();
}

class _LaneProbe extends StatelessWidget {
  const _LaneProbe(this.laneId);

  final String laneId;

  @override
  Widget build(BuildContext context) => ListView.builder(
    itemExtent: 60,
    itemCount: 40,
    itemBuilder: (_, i) => Text('$laneId-$i'),
  );
}

Future<WorkspaceCubit> _openWorkspace(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = _MemoryLayoutStore();
  final layout = WorkspaceLayoutConfig.defaults();
  await store.save(
    WorkspaceLayoutSnapshot(
      // A synced desktop layout may have edges, custom widths and collapsed
      // lanes. None should override the full-size pages on this device.
      mode: WorkspaceMode.edges,
      layout: layout.copyWith(
        laneOrder: [LaneId.right, LaneId.reader, LaneId.left],
        lanes: {
          ...layout.lanes,
          LaneId.left: layout.lanes[LaneId.left]!.copyWith(collapsed: true),
        },
      ),
      activeLaneId: LaneId.reader,
    ),
  );
  await tester.pumpWidget(
    BlocProvider(
      create: (_) => GlobalSettingCubit(),
      child: TranslationProvider(
        child: MaterialApp(
          home: BreezeWorkspacePage(
            store: store,
            debugLaneContentBuilder: _LaneProbe.new,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester
      .element(_lane(LaneId.reader).hitTestable())
      .read<WorkspaceCubit>();
}

class _MemoryLayoutStore implements WorkspaceLayoutStore {
  WorkspaceLayoutSnapshot? _snapshot;

  @override
  Future<WorkspaceLayoutSnapshot?> load() async => _snapshot;

  @override
  Future<void> save(WorkspaceLayoutSnapshot snapshot) async =>
      _snapshot = snapshot;

  @override
  Future<void> clear() async => _snapshot = null;
}

void main() {
  test(
    'workspace preferences default off, round-trip and are device-local',
    () {
      final old = GlobalSettingState.fromJson({});
      expect(old.workspaceMobileHostsDesktop, isFalse);
      expect(old.workspaceDesktopHostsMobile, isFalse);
      final json = old
          .copyWith(
            workspaceMobileHostsDesktop: true,
            workspaceDesktopHostsMobile: true,
          )
          .toJson();
      final restored = GlobalSettingState.fromJson(json);
      expect(restored.workspaceMobileHostsDesktop, isTrue);
      expect(restored.workspaceDesktopHostsMobile, isTrue);
      final synced = extractSyncableSettingsData(json);
      expect(synced, isNot(contains('workspaceMobileHostsDesktop')));
      expect(synced, isNot(contains('workspaceDesktopHostsMobile')));
    },
  );

  testWidgets('handoff lays out the offscreen reader without giving it focus', (
    tester,
  ) async {
    var layouts = 0;
    var lane = 0;
    var hasTarget = false;
    late StateSetter update;
    final readerKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return PagedSwimlaneViewport(
              laneIds: const [LaneId.right, LaneId.left, LaneId.reader],
              activeIndex: lane,
              preloadLaneId: hasTarget ? LaneId.reader : null,
              onSwipe: (_) => false,
              laneBuilder: (id) => id == LaneId.reader
                  ? LayoutBuilder(
                      key: readerKey,
                      builder: (context, constraints) {
                        layouts++;
                        expect(constraints.hasBoundedWidth, isTrue);
                        return const Text('Reader');
                      },
                    )
                  : Text(id),
            );
          },
        ),
      ),
    );
    expect(layouts, 0);
    update(() => hasTarget = true);
    await tester.pumpAndSettle();
    final readerContext = readerKey.currentContext;
    expect(readerContext, isNotNull);
    expect(layouts, greaterThan(0));
    expect(find.text(LaneId.right).hitTestable(), findsOneWidget);
    expect(find.text('Reader').hitTestable(), findsNothing);
    expect(TickerMode.of(readerContext!), isFalse);

    update(() => lane = 2);
    await tester.pumpAndSettle();
    expect(readerKey.currentContext, same(readerContext));
    expect(find.text('Reader').hitTestable(), findsOneWidget);
  });

  testWidgets('pinch reaches the reader-style viewer without paging', (
    tester,
  ) async {
    final transform = TransformationController();
    addTearDown(transform.dispose);
    var switches = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TwoFingerLaneSwipe(
          onSwipe: (_) {
            switches++;
            return true;
          },
          child: InteractiveViewer(
            transformationController: transform,
            child: const ColoredBox(color: Color(0xff000000)),
          ),
        ),
      ),
    );
    await _twoFingerMove(tester, const Offset(-65, 0), const Offset(65, 0));
    expect(transform.value.getMaxScaleOnAxis(), greaterThan(1));
    expect(switches, 0);
  });

  testWidgets(
    'touch workspace renders one full lane and swipes in saved order',
    (tester) async {
      final cubit = await _openWorkspace(tester);
      expect(cubit.state.mode, WorkspaceMode.edges);
      expect(
        tester.getRect(_lane(LaneId.reader).hitTestable()),
        const Rect.fromLTWH(0, 0, 390, 844),
      );
      expect(_lane(LaneId.right).hitTestable(), findsNothing);
      expect(_lane(LaneId.left).hitTestable(), findsNothing);

      await _twoFingerMove(
        tester,
        const Offset(-100, 0),
        const Offset(-100, 0),
      );
      expect(cubit.state.activeLaneId, LaneId.left);
      expect(cubit.state.layout.lanes[LaneId.left]!.collapsed, isTrue);
      expect(tester.getSize(_lane(LaneId.left).hitTestable()).width, 390);
      expect(find.text('left-0').hitTestable(), findsOneWidget);
      expect(_lane(LaneId.reader).hitTestable(), findsNothing);

      // No wrapping past the last lane; opposite directions both work.
      await _twoFingerMove(
        tester,
        const Offset(-100, 0),
        const Offset(-100, 0),
      );
      expect(cubit.state.activeLaneId, LaneId.left);
      await _twoFingerMove(tester, const Offset(100, 0), const Offset(100, 0));
      expect(cubit.state.activeLaneId, LaneId.reader);
      await _twoFingerMove(tester, const Offset(100, 0), const Offset(100, 0));
      expect(cubit.state.activeLaneId, LaneId.right);

      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(_lane(LaneId.right).hitTestable()),
        const Size(844, 390),
      );
      expect(_lane(LaneId.reader).hitTestable(), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'single-finger scroll, pinch and cancelled drags do not switch lanes',
    (tester) async {
      final cubit = await _openWorkspace(tester);
      await tester.dragFrom(const Offset(180, 400), const Offset(-110, 0));
      await tester.dragFrom(const Offset(180, 400), const Offset(0, -250));
      await tester.pumpAndSettle();
      final reader = _lane(LaneId.reader).hitTestable();
      final scroll = find.descendant(
        of: reader,
        matching: find.byType(Scrollable),
      );
      final offset = tester.state<ScrollableState>(scroll).position.pixels;
      expect(offset, greaterThan(100));

      await _twoFingerMove(tester, const Offset(-70, 0), const Offset(70, 0));
      await _twoFingerMove(tester, const Offset(0, 90), const Offset(0, 90));
      await _twoFingerMove(
        tester,
        const Offset(-30, 0),
        const Offset(-30, 0),
        cancel: true,
      );
      await _twoFingerMove(
        tester,
        const Offset(-100, 0),
        const Offset(-100, 0),
        thirdFinger: true,
      );
      expect(cubit.state.activeLaneId, LaneId.reader);

      // A normal lane switch keeps the previous lane's scroll state alive.
      final before = tester.state<ScrollableState>(scroll).position.pixels;
      await _twoFingerMove(
        tester,
        const Offset(-100, 0),
        const Offset(-100, 0),
      );
      expect(cubit.state.activeLaneId, LaneId.left);
      final picker = find.byTooltip(t.workspace.switchLanes).hitTestable();
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.workspace.readerEn).hitTestable());
      await tester.pumpAndSettle();
      expect(cubit.state.activeLaneId, LaneId.reader);
      expect(tester.state<ScrollableState>(scroll).position.pixels, before);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
