import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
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
    required this.getStoredPageIndex,
    required this.getCurrentChapterOrder,
    required this.getEpInfo,
    required this.isHistoryEntry,
    required this.jumpToGlobalSlot,
    this.entryHintName,
    this.initialPageIndex,
  });

  final String comicId;
  final int order;
  final String from;
  final dynamic comicInfo;
  final StringSelectCubit stringSelectCubit;
  final int Function() getStoredPageIndex;
  final int Function() getCurrentChapterOrder;
  final NormalComicEpInfo Function() getEpInfo;
  final bool Function() isHistoryEntry;
  final Future<void> Function(int target) jumpToGlobalSlot;

  /// 松散图片被提升到「所在目录那一本书」时，点开的那一张的文件名。
  final String? entryHintName;

  /// 外部源（如 Ptilo 多图作品点第 N 页打开）显式指定的初始 0 基页码。
  final int? initialPageIndex;

  final _service = ReaderHistoryService();
  StreamSubscription<String>? _statusSubscription;
  Future<void>? _loadFuture;
  bool isSkipped = false;
  bool _stopped = false;

  /// 本次这本的历史加载；重复调用返回同一个 future，可以安全 await。
  Future<void> init() => _loadFuture ??= _load();

  /// 本次这本的历史已经加载完（`init()` 的同一个 future）。
  ///
  /// 读页码之前**必须**等它：`loadHistory` 是异步的，不等就可能读到上一次
  /// 绑定留下的页码（症状：换书后停在上一次的页数）。
  Future<void> get ready => init();

  Future<void> _load() async {
    try {
      await _service.loadHistory(
        source: from,
        comicId: comicId,
        comicInfo: comicInfo,
      );
    } catch (error, stackTrace) {
      // 加载失败按「这本没有历史记录」处理：宁可从头读，也不能让上一次绑定的
      // 页码冒充这本的。
      logger.w(
        '阅读历史加载失败，按无记录处理: $from:$comicId',
        error: error,
        stackTrace: stackTrace,
      );
    }
    if (stringSelectCubit.isClosed) return;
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

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _statusSubscription?.cancel();
    await _service.stop();
  }

  int getHistoryPageIndex() => _service.lastPageIndex;

  /// 点开的那一张在当前这一本的页表里排第几；对不上（图片被移动、改名，或者
  /// 目录里根本没有它）时返回 null，退回按历史续读。
  int? _entryHintDocIndex() {
    final hint = entryHintName;
    if (hint == null || hint.isEmpty) return null;
    return findLocalEntryHintIndex(getEpInfo().docs, hint);
  }

  /// 章节成功加载后恢复历史阅读位置，仅执行一次。
  Future<void> handleHistoryScroll(BuildContext context) async {
    final isLocal = isLocalComicSource(from, comicId);
    final hintIndex = isLocal ? _entryHintDocIndex() : null;
    if (hintIndex == null && (isHistoryEntry() || isLocal)) {
      // 要读的就是历史页码：等本次这本加载完再读。不等的话，读到的是上一次
      // 绑定留在 service 里的页码 —— 换书后停在中间 / 最后一页就是这么来的。
      // 入口提示（点开的那一张）不依赖历史，所以只在真的要用时才等。
      await ready;
      if (!context.mounted) return;
    }
    // 点击的意图优先于同一个目录的上次位置；历史页码是 displayPage + 1，
    // 因此 0 基的页下标加 2 正好落在同一刻度上。
    final historyIndex = hintIndex != null
        ? hintIndex + 2
        : getHistoryPageIndex();
    logger.d(
      '阅读位置恢复 book=$comicId 历史入口=${isHistoryEntry()} local=$isLocal '
      'hint=$hintIndex 存储页=$historyIndex',
    );
    var shouldScroll =
        (isHistoryEntry() || (isLocal && historyIndex > 1)) && !isSkipped;
    if (shouldScroll) {
      shouldScroll &= (historyIndex - 1 != 0);
    }

    if (!shouldScroll) {
      if (isHistoryEntry() || (isLocal && historyIndex > 1) || isSkipped) {
        return;
      }
      final requestedPage = initialPageIndex;
      if (requestedPage != null && requestedPage > 0) {
        final totalSlots = context.read<ReaderCubit>().state.totalSlots;
        if (totalSlots <= 0) return;
        final targetIndex = requestedPage.clamp(0, totalSlots - 1);
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await Future.delayed(Duration.zero);
          if (!context.mounted) return;
          await jumpToGlobalSlot(targetIndex);
          isSkipped = true;
        });
        return;
      }
      final readSetting = context.readEffectiveReadSetting();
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

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(Duration.zero);
        if (!context.mounted) return;
        await jumpToGlobalSlot(targetIndex);
        isSkipped = true;
      });
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 延迟到下一事件循环，确保列表/分页容器完成首次布局。
      await Future.delayed(Duration.zero);
      if (!context.mounted) return;

      final cubit = context.read<ReaderCubit>();
      final readSetting = context.readEffectiveReadSetting();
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
      logger.d('阅读位置恢复 → 跳槽位 $targetIndex / 共 $totalSlots');
      await jumpToGlobalSlot(targetIndex);
      isSkipped = true;
    });
  }
}
