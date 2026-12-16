import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scrollview_observer/scrollview_observer.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/controls/slider.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';

import '../support/global_setting_test_helper.dart';

/// 直接写内存里的全局设置，不走落盘路径（组件测试不需要真实 IO）。
Widget _harness({
  required ReaderCubit readerCubit,
  required PageController pageController,
}) {
  return ProviderScope(
    child: MultiBlocProvider(
      providers: [BlocProvider.value(value: readerCubit)],
      child: MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              SliderWidget(
                observerController: ListObserverController(),
                pageController: pageController,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 最靠近 Slider 的 Directionality：LTR 时是 MaterialApp 自带的，
/// RTL 时是我们包的那层。
TextDirection _sliderDirection(WidgetTester tester) {
  Directionality? nearest;
  tester.element(find.byType(Slider)).visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Directionality) {
      nearest = widget;
      return false;
    }
    return true;
  });
  return nearest!.textDirection;
}

Future<void> _pumpWithReadMode(WidgetTester tester, int readMode) async {
  final globalStore = resetGlobalSettingForTest();
  globalStore.updateState(
    (current) => current.copyWith(
      readSetting: current.readSetting.copyWith(readMode: readMode),
    ),
  );
  final readerCubit = ReaderCubit()
    ..updateTotalSlots(10)
    ..updateCurrentSlot(2);
  final pageController = PageController();
  addTearDown(pageController.dispose);

  await tester.pumpWidget(
    _harness(readerCubit: readerCubit, pageController: pageController),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('单页从左到右：滑杆方向为 ltr', (tester) async {
    await _pumpWithReadMode(tester, kReadModeRowLtr);
    expect(_sliderDirection(tester), TextDirection.ltr);
  });

  testWidgets('单页从右到左：滑杆方向为 rtl', (tester) async {
    await _pumpWithReadMode(tester, kReadModeRowRtl);
    expect(_sliderDirection(tester), TextDirection.rtl);
  });
}
