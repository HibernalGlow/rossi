import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_controller.dart';
import 'package:zephyr/page/comic_read/controller/reader_input_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/service/operation_binding/binding_doc.dart';
import 'package:zephyr/service/operation_binding/operation_binding_store.dart';
import 'package:zephyr/src/rust/frb_generated.dart';
import 'package:zephyr/util/input/reader_input_bridge.dart';
import 'package:zephyr/util/input/reader_input_context.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart'
    as riverpod;
import 'package:zephyr/provider/global_setting_provider.dart';

/// 滚轮 × 阅读方向。真起 Rust 引擎，PageView 用和 `RowModeWidget` 同一种反转
/// （`reverse: isReverseRowReadMode(readMode)`），所以「下一页在左边」这件事是现场算出来的，
/// 不是测试里假设的。
class _Reader extends ConsumerStatefulWidget {
  const _Reader({super.key, required this.readMode, required this.start});

  final int readMode;
  final int start;

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late final PageController pages = PageController(initialPage: widget.start);
  final ScrollController scroll = ScrollController(initialScrollOffset: 800);
  final TransformationController transform = TransformationController();
  late final ReaderInputController input;

  /// 当前落在第几页：以 `PageView` 自己的索引为准（左开时它对应画面左边那一页）。
  int get slot => context.read<ReaderCubit>().state.currentSlot;

  @override
  void initState() {
    super.initState();
    final reader = context.read<ReaderCubit>()
      ..updateTotalSlots(10)
      ..updateCurrentSlot(widget.start);
    input = ReaderInputController(
      ref: ref,
      context: context,
      readerCubit: reader,
      pageController: pages,
      scrollController: scroll,
      transformationController: transform,
      onToggleMenu: () {},
      onToggleDesktopFullscreen: () async {},
      onRefreshState: () => setState(() {}),
      isScrollLockedByMultiTouch: () => false,
      onUpdateScrollLock: (_) {},
      buildColumnMode: (_) => const SizedBox.shrink(),
      buildRowMode: () => PageView.builder(
        controller: pages,
        reverse: isReverseRowReadMode(widget.readMode),
        itemCount: 10,
        onPageChanged: reader.updateCurrentSlot,
        itemBuilder: (_, i) => Text('$i'),
      ),
    );
    input.setActionController(
      ReaderActionController(
        context: context,
        ref: ref,
        scrollController: scroll,
        pageController: pages,
      ),
    );
    input.init();
  }

  @override
  void dispose() {
    input.dispose();
    pages.dispose();
    scroll.dispose();
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => input.buildInteractiveViewer();
}

Future<_ReaderState> _mount(
  WidgetTester tester, {
  required int readMode,
  required bool noAnimation,
  required String bindingsDocJson,
  bool? invertWheel = false,
  bool bindingsRuntime = true,
}) async {
  final cubit = GlobalSettingCubit()
    ..emit(
      GlobalSettingState().copyWith(
        readSetting: ReadSettingState(
          readMode: readMode,
          noAnimation: noAnimation,
        ),
        operationBindingSetting: OperationBindingSettingState(
          bindingsRuntime: bindingsRuntime,
          bindingsJson: bindingsDocJson,
          // 判据要的是「方向词 == 内容方向」那一格，所以显式关掉平台默认
          // （macOS 上默认是按手算的，见 `wheelDirectionFollowsHand`）。
          invertWheelDirection: invertWheel,
        ),
      ),
    );
  ReaderInputBridge.instance.setActiveContexts({ReaderInputContext.reader});
  tester.view.physicalSize = const Size(1100, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final key = GlobalKey<_ReaderState>();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        globalSettingNotifierProvider.overrideWithValue(cubit.state),
        riverpod.comicReadPreferenceNotifierProvider.overrideWithValue(
          const riverpod.ComicReadPreferenceState(),
        ),
      ],
      child: MaterialApp(
        home: MultiBlocProvider(
          providers: [
            // 上游的 readEffectiveReadSetting() 要求树上有这个 cubit（真机由 main.dart 注册）。
            BlocProvider<ComicReadPreferenceCubit>(
              create: (_) => ComicReadPreferenceCubit(),
            ),
            BlocProvider<GlobalSettingCubit>.value(value: cubit),
            BlocProvider(create: (_) => ReaderCubit()),
          ],
          child: _Reader(key: key, readMode: readMode, start: 3),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

Future<void> _wheel(WidgetTester tester, double dy) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      kind: PointerDeviceKind.mouse,
      position: const Offset(300, 300),
      scrollDelta: Offset(0, dy),
    ),
  );
  await tester.pumpAndSettle();
}

/// 把出厂滚轮那两行的动作换掉，模拟「还留着旧口径」的表。
String _wheelRowsWith({required String down, required String up}) {
  final rows = parseBindings(OperationBindingStore.factoryBindingsJson())!;
  for (final row in rows) {
    final input = row['input'] as Map<String, dynamic>;
    if (input['device'] != InputDevice.wheel) continue;
    row['action'] = input['direction'] == 'down' ? down : up;
  }
  return encodeBindingsDoc(rows);
}

void main() {
  setUpAll(() async => RustLib.init());

  // 出厂表由 Rust 生成，只能在 `RustLib.init()` 之后现取（放 main() 顶层会抢在 setUpAll 前）。
  String factory() => OperationBindingStore.factoryBindingsJson();

  for (final readMode in [kReadModeRowLtr, kReadModeRowRtl]) {
    final open = readMode == kReadModeRowRtl ? '左开（下一页在左）' : '右开';
    for (final noAnimation in [true, false]) {
      testWidgets('$open · ${noAnimation ? '无动画' : '带动画'}：下滚=下一页、上滚=上一页', (
        tester,
      ) async {
        final reader = await _mount(
          tester,
          readMode: readMode,
          noAnimation: noAnimation,
          bindingsDocJson: factory(),
        );
        expect(reader.slot, 3);

        await _wheel(tester, 40);
        expect(reader.slot, 4, reason: '$open 下滚必须前进一页');

        await _wheel(tester, -40);
        expect(reader.slot, 3, reason: '$open 上滚必须退回一页');
      });
    }
  }

  testWidgets('旧口径的空间滚轮行仍随方向翻转（迁移前的行为可复现）', (tester) async {
    final spatial = _wheelRowsWith(
      down: BindingAction.pageLeft,
      up: BindingAction.pageRight,
    );

    for (final readMode in [kReadModeRowLtr, kReadModeRowRtl]) {
      final reader = await _mount(
        tester,
        readMode: readMode,
        noAnimation: true,
        bindingsDocJson: spatial,
      );
      await _wheel(tester, 40);
      // 右开：向左翻 = 退回。左开：向左翻 = 前进 —— 空间族就是为画面左右而生的。
      expect(
        reader.slot,
        readMode == kReadModeRowRtl ? 4 : 2,
        reason: '空间动作的方向解释必须留在引擎里',
      );
    }
  });

  /// macOS 的系统「自然滚动」在 dy 里已经翻过一次，开了这颗之后方向词改按**手**算：
  /// 物理下滚在这台机器上给的是 `dy < 0`，它必须命中出厂那行「下滚 = 下一页」。
  testWidgets('滚轮按手算时，物理下滚仍是下一页（两个方向都一样）', (tester) async {
    for (final readMode in [kReadModeRowLtr, kReadModeRowRtl]) {
      final reader = await _mount(
        tester,
        readMode: readMode,
        noAnimation: true,
        bindingsDocJson: factory(),
        invertWheel: true,
      );
      await _wheel(tester, -40);
      expect(reader.slot, 4, reason: '物理下滚（macOS 给 dy<0）必须前进');
      await _wheel(tester, 40);
      expect(reader.slot, 3, reason: '物理上滚必须退回');
    }
  });

  /// 触控板与鼠标走的是两条采集口（PointerPanZoomUpdate vs PointerScroll），
  /// 但方向词必须同一份判定。macOS 按手算时，Mac 触控板「两指上推 = 向下滚 =
  /// 下一页」给的是 panDelta.dy < 0，必须命中出厂那行「下滚 = 下一页」。
  /// 这条钉死生产默认（invertWheelDirection=null 在 macOS 解析为 true）下的触控板方向，
  /// 防止累加阈值那轮改动把触控板方向翻过来。
  testWidgets('触控板按手算时，物理下滚（两指上推）仍是下一页', (tester) async {
    for (final readMode in [kReadModeRowLtr, kReadModeRowRtl]) {
      final reader = await _mount(
        tester,
        readMode: readMode,
        noAnimation: true,
        bindingsDocJson: factory(),
        invertWheel: true,
      );
      expect(reader.slot, 3);

      await tester.sendEventToBinding(
        const PointerPanZoomStartEvent(position: Offset(300, 300)),
      );
      await tester.sendEventToBinding(
        const PointerPanZoomUpdateEvent(
          position: Offset(300, 300),
          panDelta: Offset(0, -40),
        ),
      );
      await tester.sendEventToBinding(const PointerPanZoomEndEvent());
      await tester.pumpAndSettle();
      expect(reader.slot, 4, reason: '触控板物理下滚必须前进一页');

      await tester.sendEventToBinding(
        const PointerPanZoomStartEvent(position: Offset(300, 300)),
      );
      await tester.sendEventToBinding(
        const PointerPanZoomUpdateEvent(
          position: Offset(300, 300),
          panDelta: Offset(0, 40),
        ),
      );
      await tester.sendEventToBinding(const PointerPanZoomEndEvent());
      await tester.pumpAndSettle();
      expect(reader.slot, 3, reason: '触控板物理上滚必须退回一页');
    }
  });

  /// 采集端那一份判定必须**三处共用**：绑定表关掉时走的是旧硬编码滚轮，
  /// 它若不吃同一个开关，同一个手势会在「开/关绑定表」下走出两种方向。
  testWidgets('绑定表没启用时，旧硬编码滚轮吃同一个判定', (tester) async {
    final reader = await _mount(
      tester,
      readMode: kReadModeRowRtl,
      noAnimation: true,
      bindingsDocJson: factory(),
      invertWheel: true,
      bindingsRuntime: false,
    );
    await _wheel(tester, -40);
    expect(reader.slot, 4);
  });

  test('平台默认只在用户没表态时生效', () {
    final platformDefault = !kIsWeb && Platform.isMacOS;
    expect(
      OperationBindingStore.wheelDirectionFollowsHand(
        const OperationBindingSettingState(),
      ),
      platformDefault,
    );
    for (final explicit in [true, false]) {
      expect(
        OperationBindingStore.wheelDirectionFollowsHand(
          OperationBindingSettingState(invertWheelDirection: explicit),
        ),
        explicit,
        reason: '用户表过态就永远听他的，不再跟随平台',
      );
    }
  });

  test('出厂滚轮行绑的是语义族，不是空间族', () {
    final rows = parseBindings(factory())!;
    final wheel = rows
        .where((row) => (row['input'] as Map)['device'] == InputDevice.wheel)
        .toList();
    expect(wheel, hasLength(2));
    for (final row in wheel) {
      final direction = (row['input'] as Map)['direction'];
      expect(
        row['action'],
        direction == 'down'
            ? BindingAction.nextPage
            : BindingAction.previousPage,
        reason: '滚轮只有一根轴，出厂行不许随左右开翻转',
      );
    }
  });
}
