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
/// 所有读写与后台任务均已下沉到 [ReaderHistoryService]。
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
    ReaderHistoryService? service,
  }) : _service = service ?? ReaderHistoryService();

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

  final ReaderHistoryService _service;
  StreamSubscription<String>? _statusSubscription;
  Future<void>? _loadFuture;
  bool isSkipped = false;
  bool _restoring = false;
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
    if (_stopped || stringSelectCubit.isClosed) return;
    _statusSubscription = _service.statusStream.listen((status) {
      if (!stringSelectCubit.isClosed) {
        stringSelectCubit.setDate(status);
      }
    });
  }

  void _startSaving() {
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

  Future<void> stop() {
    _stopped = true;
    unawaited(_statusSubscription?.cancel());
    _statusSubscription = null;
    return _service.stop();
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
    if (_stopped || _restoring || isSkipped) return;
    final reader = context.read<ReaderCubit>();
    if (reader.state.totalSlots <= 0) return;
    _restoring = true;
    final initialSlot = reader.state.currentSlot;
    try {
      // onReady 会在重建时反复触发。布局与历史都就绪后再保存，避免用首屏
      // 覆盖尚未读回的位置。先订阅这一帧的结束，避免等数据库时错过回调。
      final layout = WidgetsBinding.instance.endOfFrame;
      await ready;
      await layout;
      if (_stopped || !context.mounted || reader.state.totalSlots <= 0) return;
      if (reader.state.currentSlot == initialSlot) {
        final target = _resolveTarget(context);
        if (target != null) {
          await jumpToGlobalSlot(target.clamp(0, reader.state.totalSlots - 1));
        }
      }
      if (_stopped || !context.mounted) return;
      isSkipped = true;
      _startSaving();
    } finally {
      _restoring = false;
    }
  }

  int? _resolveTarget(BuildContext context) {
    final isLocal = isLocalComicSource(from, comicId);
    final hintIndex = isLocal ? _entryHintDocIndex() : null;
    // 点开的图片优先于所在目录的历史。历史页码为 0 基下标加 2。
    final historyIndex = hintIndex != null
        ? hintIndex + 2
        : getHistoryPageIndex();
    final readSetting = context.readEffectiveReadSetting();
    final seamless = context.read<ReaderSeamlessCubit>();
    if (isHistoryEntry() || (isLocal && historyIndex > 1)) {
      if (historyIndex == 1) return null;
      final localSlot = getSlotIndexFromStoredHistoryPage(
        storedHistoryPage: historyIndex,
        enableDoublePage: readSetting.doublePageMode,
        insertLeadingBlank:
            readSetting.doublePageMode && readSetting.doublePageLeadingBlank,
      );
      return seamless.isSeamlessEnabled()
          ? seamless.resolveHistoryGlobalSlot(localSlot, readSetting)
          : localSlot;
    }
    final requestedPage = initialPageIndex;
    if (requestedPage != null && requestedPage > 0) return requestedPage;
    if (!seamless.isSeamlessEnabled()) return null;
    final target = seamless.resolveEntryDefaultGlobalSlot(readSetting);
    return target == 0 ? null : target;
  }
}
