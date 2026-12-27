import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollview_observer/scrollview_observer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/controller/reader_volume_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/model/seamless_transition_state.dart';
import 'package:zephyr/page/comic_read/widgets/modes/column_mode.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';

class _Observation implements ListViewObserveModel {
  @override
  List<int> get displayingChildIndexList => [1, 2, 3];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('条漫切换布局时忽略旧视口，恢复后可再次滚入同一槽位', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = GlobalSettingCubit();
    final reader = ReaderCubit()
      ..updateTotalSlots(8)
      ..updateCurrentSlot(5);
    final scroll = ScrollController();
    final observer = ListObserverController(controller: scroll);
    addTearDown(settings.close);
    addTearDown(reader.close);
    addTearDown(scroll.dispose);
    var suppress = true;
    final changes = <int>[];
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: reader),
          BlocProvider(create: (_) => ComicReadPreferenceCubit()),
          BlocProvider(
            create: (_) => ReaderPresentationCubit(settings: settings),
          ),
        ],
        child: MaterialApp(
          home: ColumnModeWidget(
            entries: List.generate(
              8,
              (i) => ReadModeEntry.transition(
                chapterOrder: i + 1,
                chapterTitle: 'next',
                previousChapterOrder: i,
                previousChapterTitle: 'prev',
                transitionStatus: SeamlessTransitionStatus.ready,
              ),
            ),
            enableDoublePage: false,
            isRtl: false,
            comicId: 'book',
            from: 'local',
            scrollController: scroll,
            observerController: observer,
            volumeController: ReaderVolumeController(),
            onUserScrollActiveChanged: (_) {},
            onTransitionAction: (_) {},
            onGlobalSlotChanged: changes.add,
            shouldIgnoreSlotSync: () => suppress,
          ),
        ),
      ),
    );
    final observe = tester
        .widget<ListViewObserver>(find.byType(ListViewObserver))
        .onObserve!;
    observe(_Observation());
    expect(changes, isEmpty);
    expect(reader.state.currentSlot, 5);
    suppress = false;
    observe(_Observation());
    expect(reader.state.currentSlot, 2);
    suppress = true;
    reader.updateCurrentSlot(6);
    observe(_Observation());
    expect(reader.state.currentSlot, 6);
    suppress = false;
    observe(_Observation());
    expect(changes, [2, 2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
