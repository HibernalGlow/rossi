import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/service/reader/reader_history_service.dart';
import 'package:zephyr/page/comic_read/controller/reader_history_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/type/enum.dart';

class _DelayedHistory extends ReaderHistoryService {
  final loaded = Completer<void>();
  int starts = 0;
  HistorySnapshot Function()? snapshot;

  @override
  Future<void> loadHistory({
    required String source,
    required String comicId,
    required dynamic comicInfo,
  }) => loaded.future;

  @override
  int get lastPageIndex => 7;

  @override
  void startPeriodicSave(HistorySnapshot Function() provider) {
    starts++;
    snapshot = provider;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final action in ['重建只恢复一次并保存最终槽位', '历史加载时手动翻页', '历史加载时关闭']) {
    testWidgets(action, (tester) async {
      final moved = action == '历史加载时手动翻页';
      final closed = action == '历史加载时关闭';
      const book = '/local/book.cbz';
      final service = _DelayedHistory();
      final reader = ReaderCubit()..updateTotalSlots(12);
      final status = StringSelectCubit();
      final jumps = <int>[];
      final controller = ReaderHistoryController(
        service: service,
        comicId: book,
        order: 0,
        from: 'local',
        comicInfo: book,
        stringSelectCubit: status,
        getStoredPageIndex: () => reader.state.currentSlot + 2,
        getCurrentChapterOrder: () => 0,
        getEpInfo: () => NormalComicEpInfo(length: 12),
        isHistoryEntry: () => false,
        jumpToGlobalSlot: (slot) async {
          jumps.add(slot);
          reader.updateCurrentSlot(slot);
        },
      );
      addTearDown(reader.close);
      addTearDown(status.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: reader),
            BlocProvider(create: (_) => GlobalSettingCubit()),
            BlocProvider(create: (_) => ComicReadPreferenceCubit()),
            BlocProvider(
              create: (_) => ReaderSeamlessCubit(
                comicId: book,
                from: 'local',
                type: ComicEntryType.normal,
                comicInfo: book,
                initialOrder: 0,
              ),
            ),
          ],
          child: const SizedBox.shrink(),
        ),
      );
      final context = tester.element(find.byType(SizedBox));
      final first = controller.handleHistoryScroll(context);
      await controller.handleHistoryScroll(context);
      await tester.pump();
      expect(service.starts, 0);
      if (moved) reader.updateCurrentSlot(3);
      if (closed) await controller.stop();
      service.loaded.complete();
      await tester.pump();
      await first;
      if (closed) {
        expect(service.starts, 0);
        expect(jumps, isEmpty);
        return;
      }
      expect(reader.state.currentSlot, moved ? 3 : 5);
      reader.updateCurrentSlot(9);
      await controller.handleHistoryScroll(context);
      expect(jumps, moved ? isEmpty : [5]);
      expect(service.starts, 1);
      expect(service.snapshot!().pageIndex, 11);
      final exiting = controller.stop();
      expect(controller.stop(), same(exiting));
      await exiting;
    });
  }
}
