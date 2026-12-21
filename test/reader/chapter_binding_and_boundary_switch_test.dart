import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_controller.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_dispatcher.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/operation_binding/binding_action_presentation.dart';
import 'package:zephyr/service/notify/notify_gateway.dart';
import 'package:zephyr/service/notify/notify_topic.dart';
import 'package:zephyr/service/operation_binding/action_labels.dart';
import 'package:zephyr/service/operation_binding/binding_doc.dart';
import 'package:zephyr/service/operation_binding/operation_binding_store.dart';
import 'package:zephyr/service/reader/switch_toast_service.dart';

void main() {
  test('ReadSettingState.pageTurnBoundarySwitchChapter defaults to true and round-trips JSON', () {
    const defaults = ReadSettingState();
    expect(defaults.pageTurnBoundarySwitchChapter, isTrue);

    final fromEmpty = ReadSettingState.fromJson(const <String, dynamic>{});
    expect(fromEmpty.pageTurnBoundarySwitchChapter, isTrue);

    final disabled = defaults.copyWith(pageTurnBoundarySwitchChapter: false);
    final json = disabled.toJson();
    expect(json['pageTurnBoundarySwitchChapter'], isFalse);

    final restored = ReadSettingState.fromJson(json);
    expect(restored.pageTurnBoundarySwitchChapter, isFalse);
  });

  test('chapter binding actions have localized labels and icons', () {
    const nextInfo = BindingActionInfo(
      id: BindingAction.nextChapter,
      label: '下一章',
      category: 'navigation',
      categoryLabel: '导航',
      implemented: true,
    );
    const prevInfo = BindingActionInfo(
      id: BindingAction.previousChapter,
      label: '上一章',
      category: 'navigation',
      categoryLabel: '导航',
      implemented: true,
    );
    expect(actionLabel(nextInfo), t.reader.nextChapter);
    expect(actionLabel(prevInfo), t.reader.previousChapter);
    expect(bindingActionIcon(BindingAction.nextChapter), AppGlyphs.skipNext);
    expect(
      bindingActionIcon(BindingAction.previousChapter),
      AppGlyphs.skipPrevious,
    );
  });

  testWidgets(
    'ReaderActionDispatcher routes next/previous chapter actions to onSwitchChapter',
    (tester) async {
      final calls = <bool>[];
      late ReaderActionDispatcher dispatcher;
      late ReaderActionDispatcher unwiredDispatcher;

      final readerCubit = ReaderCubit()..updateTotalSlots(3);
      addTearDown(readerCubit.close);
      final pageController = PageController(initialPage: 0);
      final scrollController = ScrollController();
      addTearDown(pageController.dispose);
      addTearDown(scrollController.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: BlocProvider<ReaderCubit>.value(
            value: readerCubit,
            child: MaterialApp(
              home: Consumer(
                builder: (context, ref, _) {
                  final actions = ReaderActionController(
                    context: context,
                    ref: ref,
                    scrollController: scrollController,
                    pageController: pageController,
                  );
                  dispatcher = ReaderActionDispatcher(
                    context: context,
                    actions: actions,
                    onToggleMenu: () {},
                    onToggleFullscreen: () async {},
                    onOpenSettings: () {},
                    onResetView: () {},
                    onOpenRadialMenu: () {},
                    onConfirmRadialMenu: () => false,
                    onSwitchChapter: (previous) async {
                      calls.add(previous);
                    },
                  );
                  unwiredDispatcher = ReaderActionDispatcher(
                    context: context,
                    actions: actions,
                    onToggleMenu: () {},
                    onToggleFullscreen: () async {},
                    onOpenSettings: () {},
                    onResetView: () {},
                    onOpenRadialMenu: () {},
                    onConfirmRadialMenu: () => false,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(
        dispatcher.dispatch(BindingAction.nextChapter, fromKeyboard: true),
        isTrue,
      );
      expect(
        dispatcher.dispatch(BindingAction.previousChapter, fromKeyboard: false),
        isTrue,
      );
      expect(calls, <bool>[false, true]);

      expect(
        unwiredDispatcher.dispatch(
          BindingAction.nextChapter,
          fromKeyboard: true,
        ),
        isFalse,
      );
      expect(
        unwiredDispatcher.dispatch(
          BindingAction.previousChapter,
          fromKeyboard: true,
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'ReaderActionController respects pageTurnBoundarySwitchChapter at boundaries',
    (tester) async {
      final boundarySwitches = <bool>[];
      final readerCubit = ReaderCubit()
        ..updateTotalSlots(2)
        ..updateCurrentSlot(0);
      addTearDown(readerCubit.close);
      final pageController = PageController(initialPage: 0);
      final scrollController = ScrollController();
      addTearDown(pageController.dispose);
      addTearDown(scrollController.dispose);

      late ReaderActionController controller;
      final originalSetting = GlobalSettingStore.instance.state.readSetting;
      addTearDown(() {
        GlobalSettingStore.instance.updateReadSetting((_) => originalSetting);
      });
      GlobalSettingStore.instance.updateReadSetting(
        (current) => current.copyWith(
          readMode: 1,
          noAnimation: true,
          pageTurnBoundarySwitchChapter: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: BlocProvider<ReaderCubit>.value(
            value: readerCubit,
            child: MaterialApp(
              home: Consumer(
                builder: (context, ref, _) {
                  controller = ReaderActionController(
                    context: context,
                    ref: ref,
                    scrollController: scrollController,
                    pageController: pageController,
                    canAdvanceNext: () => true,
                    onBoundaryChapterSwitch: (previous) async {
                      boundarySwitches.add(previous);
                    },
                  );
                  return PageView(
                    controller: pageController,
                    children: const [SizedBox.expand(), SizedBox.expand()],
                  );
                },
              ),
            ),
          ),
        ),
      );

      // At first page (slot 0), turning previous triggers previous chapter when enabled.
      controller.onPageActionPrev();
      await tester.pump();
      expect(boundarySwitches, <bool>[true]);

      // Turn to last page (slot 1), then turning next triggers next chapter when enabled.
      controller.onPageActionNext();
      await tester.pump();
      readerCubit.updateCurrentSlot(1);
      controller.onPageActionNext();
      await tester.pump();
      expect(boundarySwitches, <bool>[true, false]);

      // Disable boundary switch: neither boundary triggers chapter switch.
      GlobalSettingStore.instance.updateReadSetting(
        (current) => current.copyWith(pageTurnBoundarySwitchChapter: false),
      );
      await tester.pump();

      boundarySwitches.clear();
      controller.onPageActionNext();
      await tester.pump();
      expect(boundarySwitches, isEmpty);

      pageController.jumpToPage(0);
      readerCubit.updateCurrentSlot(0);
      await tester.pump();
      controller.onPageActionPrev();
      await tester.pump();
      expect(boundarySwitches, isEmpty);
    },
  );

  group('SwitchToastService chapter & boundary notifications', () {
    final received = <NotifyEvent>[];
    SwitchToastSettingState settings = const SwitchToastSettingState();

    setUp(() {
      received.clear();
      settings = const SwitchToastSettingState();
      NotifyGateway.instance.attach(received.add);
      SwitchToastService.instance.settingsSourceOverride = () => settings;
      SwitchToastService.instance.resetForTest();
    });

    tearDown(() {
      SwitchToastService.instance.resetForTest();
      SwitchToastService.instance.settingsSourceOverride = null;
      NotifyGateway.instance.detach();
    });

    test('SwitchToastSettingState.enableChapter defaults to true and round-trips JSON', () {
      const defaults = SwitchToastSettingState();
      expect(defaults.enableChapter, isTrue);

      final fromEmpty = SwitchToastSettingState.fromJson(
        const <String, dynamic>{},
      );
      expect(fromEmpty.enableChapter, isTrue);

      final disabled = defaults.copyWith(enableChapter: false);
      final json = disabled.toJson();
      expect(json['enableChapter'], isFalse);
      expect(SwitchToastSettingState.fromJson(json).enableChapter, isFalse);
    });

    test('notifyChapterSwitch submits NotifyTopic.readerSwitch, respects toggle, and deduplicates', () {
      SwitchToastService.instance.notifyChapterSwitch(
        previous: false,
        chapterName: '第 2 话',
      );
      expect(received, hasLength(1));
      expect(received.single.topic, NotifyTopic.readerSwitch);
      expect(received.single.title, '已切换到下一章');
      expect(received.single.message, '第 2 话');

      // Same payload within 500ms is deduplicated.
      SwitchToastService.instance.notifyChapterSwitch(
        previous: false,
        chapterName: '第 2 话',
      );
      expect(received, hasLength(1));

      // Fallback without chapter name uses direction as message.
      SwitchToastService.instance.notifyChapterSwitch(previous: true);
      expect(received, hasLength(2));
      expect(received.last.topic, NotifyTopic.readerSwitch);
      expect(received.last.title, isNull);
      expect(received.last.message, '已切换到上一章');

      // Disabled switch suppresses chapter notifications.
      settings = const SwitchToastSettingState(enableChapter: false);
      SwitchToastService.instance.notifyChapterSwitch(
        previous: false,
        chapterName: '第 3 话',
      );
      expect(received, hasLength(2));
    });

    test('notifyChapterBoundary and notifyFirstPage route through NotifyTopic.readerSwitch', () {
      // Implicit boundary is gated by enableBoundaryToast (default false).
      SwitchToastService.instance.notifyChapterBoundary(previous: true);
      SwitchToastService.instance.notifyFirstPage();
      expect(received, isEmpty);

      // Explicit user-initiated action bypasses enableBoundaryToast.
      SwitchToastService.instance.notifyChapterBoundary(
        previous: true,
        userInitiated: true,
      );
      expect(received, hasLength(1));
      expect(received.single.topic, NotifyTopic.readerSwitch);
      expect(received.single.userInitiated, isTrue);
      expect(received.single.message, '已经是第一章');

      // Enabling boundary toast allows first-page notification.
      settings = const SwitchToastSettingState(enableBoundaryToast: true);
      SwitchToastService.instance.notifyFirstPage();
      expect(received, hasLength(2));
      expect(received.last.topic, NotifyTopic.readerSwitch);
      expect(received.last.message, '已经是第一页');
    });
  });
}
