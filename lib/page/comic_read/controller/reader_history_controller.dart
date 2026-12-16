import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/reader/reader_history_service.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';

/// 阅读器历史记录控制器。
///
/// 封装历史服务调用、状态文本同步与历史位置恢复。
/// 所有 ObjectBox 与 worker isolate 副作用均已下沉到 [ReaderHistoryService]。
class ReaderHistoryController {
  ReaderHistoryController({
    required this.comicId,
    required this.order,
    required this.from,
    required this.comicInfo,
    required this.stringSelectCubit,
    required this.readEffectiveSetting,
    required this.getStoredPageIndex,
    required this.getCurrentChapterOrder,
    required this.getEpInfo,
    required this.isHistoryEntry,
    required this.jumpToGlobalSlot,
  });

  final String comicId;
  final int order;
  final String from;
  final dynamic comicInfo;
  final StringSelectCubit stringSelectCubit;

  /// 有效阅读设置（全局 + 本漫覆盖），由阅读页构造闭包注入。
  ///
  /// 周期性落盘的回调可能在 widget 卸载后仍被触发一次，这里不持有
  /// `WidgetRef` / `BuildContext`，闭包内部走进程级单例，始终有效。
  final ReadSettingState Function() readEffectiveSetting;
  final int Function() getStoredPageIndex;
  final int Function() getCurrentChapterOrder;
  final NormalComicEpInfo Function() getEpInfo;
  final bool Function() isHistoryEntry;
  final Future<void> Function(int target) jumpToGlobalSlot;

  final _service = ReaderHistoryService.instance;
  StreamSubscription<String>? _statusSubscription;
  bool isSkipped = false;
  bool _historyLoadCompleted = false;
  bool _isHandlingHistoryScroll = false;

  Future<void> init() async {
    await _service.loadHistory(
      source: from,
      comicId: comicId,
      comicInfo: comicInfo,
    );
    _historyLoadCompleted = true;
    _statusSubscription = _service.statusStream.listen((status) {
      if (!stringSelectCubit.isClosed) {
        stringSelectCubit.setDate(status);
      }
    });
  }

  void markLoaded() {
    _service.markLoaded();
    _service.startPeriodicSave(
      () => HistorySnapshot(
        pageIndex: getStoredPageIndex(),
        chapterOrder: getCurrentChapterOrder(),
        epInfo: getEpInfo(),
      ),
    );
    _service.markCurrentChapterRead();
  }

  void stop() {
    _statusSubscription?.cancel();
    _service.stop();
  }

  int getHistoryPageIndex() => _service.lastPageIndex;

  /// 章节成功加载后恢复历史阅读位置，仅执行一次。
  Future<void> handleHistoryScroll(BuildContext context) async {
    if (isSkipped || _isHandlingHistoryScroll) return;

    if (context.read<ReaderCubit>().state.currentSlot > 0) {
      isSkipped = true;
      return;
    }

    var shouldScroll = isHistoryEntry();
    final historyIndex = getHistoryPageIndex();
    if (shouldScroll) {
      shouldScroll &= (historyIndex - 1 != 0);
    }

    if (!shouldScroll) {
      if (isHistoryEntry()) {
        if (_historyLoadCompleted) {
          isSkipped = true;
        }
        return;
      }
      final readSetting = readEffectiveSetting();
      final seamlessCubit = context.read<ReaderSeamlessCubit>();
      if (!seamlessCubit.isSeamlessEnabled()) {
        isSkipped = true;
        return;
      }

      final totalSlots = context.read<ReaderCubit>().state.totalSlots;
      if (totalSlots <= 0) return;
      final targetIndex = seamlessCubit
          .resolveEntryDefaultGlobalSlot(readSetting)
          .clamp(0, totalSlots - 1);
      if (targetIndex == 0) {
        isSkipped = true;
        return;
      }

      _isHandlingHistoryScroll = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await Future.delayed(Duration.zero);
          if (!context.mounted) return;
          await jumpToGlobalSlot(targetIndex);
          isSkipped = true;
        } finally {
          _isHandlingHistoryScroll = false;
        }
      });
      return;
    }

    _isHandlingHistoryScroll = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // 延迟到下一事件循环，确保列表/分页容器完成首次布局。
        await Future.delayed(Duration.zero);
        if (!context.mounted) return;

        final cubit = context.read<ReaderCubit>();
        final readSetting = readEffectiveSetting();
        final totalSlots = cubit.state.totalSlots;
        if (totalSlots <= 0) return;

        final enableDoublePage = readSetting.doublePageMode;
        var targetIndex = getSlotIndexFromStoredHistoryPage(
          storedHistoryPage: historyIndex,
          enableDoublePage: enableDoublePage,
          insertLeadingBlank:
              enableDoublePage && readSetting.doublePageLeadingBlank,
        );
        final seamlessCubit = context.read<ReaderSeamlessCubit>();
        if (seamlessCubit.isSeamlessEnabled()) {
          targetIndex = seamlessCubit.resolveHistoryGlobalSlot(
            targetIndex,
            readSetting,
          );
        }
        targetIndex = targetIndex.clamp(0, totalSlots - 1);
        await jumpToGlobalSlot(targetIndex);
        isSkipped = true;
      } finally {
        _isHandlingHistoryScroll = false;
      }
    });
  }
}
