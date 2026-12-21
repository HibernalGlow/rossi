import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/page/comic_read/controller/reader_navigation_notice_guard.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/adapters/download_chapter_matcher.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/page/comic_read/type/chapter_extern.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/switch_toast_service.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/toast.dart';

class JumpChapter {
  final ReaderNavigationNoticeOnce _noticeGuard = ReaderNavigationNoticeOnce();
  bool _haveNext;
  bool _havePrev;
  ExternalReaderChapterSession? get externalSession => switch (comicInfo) {
    ExternalReaderChapterLaunch(:final session) => session,
    _ => null,
  };
  bool get haveNext => externalSession?.haveNext ?? _haveNext;
  set haveNext(bool value) => _haveNext = value;
  bool get havePrev => externalSession?.havePrevious ?? _havePrev;
  set havePrev(bool value) => _havePrev = value;
  int currentChapterIndex;
  String from;
  List<UnifiedComicChapterRef> chapters;
  int order;
  String chapterId;
  String requestId;
  String storageChapterId;
  String logicalKey;
  ChapterExtern chapterExtern;
  dynamic comicInfo;
  String comicId;
  ComicEntryType resolvedEntryType;
  int totalChapterCount;

  JumpChapter._({
    required bool haveNext,
    required bool havePrev,
    required this.currentChapterIndex,
    required this.from,
    required this.chapters,
    required this.order,
    required this.chapterId,
    required this.requestId,
    required this.storageChapterId,
    required this.logicalKey,
    required this.chapterExtern,
    required this.comicInfo,
    required this.comicId,
    required this.resolvedEntryType,
    required this.totalChapterCount,
  }) : _haveNext = haveNext,
       _havePrev = havePrev;

  Future<void> jumpToChapter(BuildContext context, bool isPrev) async {
    final session = externalSession;
    if (session != null) {
      final beforeId = session.current.id;
      await _openExternalChapter(
        context,
        () => session.openAdjacent(previous: isPrev),
      );
      if (session.current.id != beforeId) {
        SwitchToastService.instance.notifyChapterSwitch(
          previous: isPrev,
          chapterName: session.current.name,
        );
      }
      return;
    }
    final router = AutoRouter.of(context);
    final stringSelectCubit = context.read<StringSelectCubit>();
    final index = chapters.indexWhere(
      (chapter) => _matchesCurrentChapter(chapter),
    );
    if (index < 0) {
      return;
    }
    UnifiedComicChapterRef target;
    if (isPrev) {
      if (index == 0) {
        return;
      }
      target = chapters[index - 1];
    } else {
      if (index >= chapters.length - 1) {
        return;
      }
      target = chapters[index + 1];
    }
    const adapter = DownloadChapterAdapter();
    final chapter = adapter.fromChapterRef(target);
    // 在线阅读中切章时统一查库：目标章已下载则切到本地，不再看当前来源。
    dynamic useComicInfo = comicInfo;
    var useType = resolvedEntryType;
    var useEpsNumber = totalChapterCount;
    DownloadChapter useChapter = chapter;
    if (resolvedEntryType == ComicEntryType.normal ||
        resolvedEntryType == ComicEntryType.history) {
      final lookupScope = '$from:$comicId:${chapter.id}';
      await guardReaderChapterNavigation(
        'lookupDownloadedChapter',
        () async {
          final lookup = await DownloadServiceManager.instance
              .lookupDownloadedChapter(
                from: from,
                comicId: comicId,
                chapterKeys: <String>[chapter.id, chapter.effectiveRequestId],
                includeRecord: true,
              );
          final local = lookup.chapter;
          final record = lookup.record;
          if (local != null && record != null) {
            useComicInfo = record;
            useType = resolvedEntryType == ComicEntryType.history
                ? ComicEntryType.historyAndDownload
                : ComicEntryType.download;
            useEpsNumber = lookup.chapterCount;
            useChapter = local;
          }
        },
        isMounted: () => context.mounted,
        onLog: (op, error, stack) =>
            logger.w('$op failed: $error', stackTrace: stack),
        formatMessage: (_) => '章节本地缓存查询失败，已尝试在线打开',
        onNotify: (message) => showErrorToast(message, context: context),
        notice: _noticeGuard,
        noticeScope: lookupScope,
        succeeded: () => true,
      );
    }
    if (!context.mounted) return;
    order = useChapter.order;
    chapterId = useChapter.id;
    requestId = useChapter.effectiveRequestId;
    storageChapterId = useChapter.effectiveStorageId;
    logicalKey = useChapter.id;
    chapterExtern = ChapterExtern.from(useChapter.extern);

    if (!context.mounted) return;
    SwitchToastService.instance.notifyChapterSwitch(
      previous: isPrev,
      chapterName: target.name,
    );
    router.replace(
      ComicReadRoute(
        key: Key(Uuid().v4()),
        comicInfo: useComicInfo,
        comicId: comicId,
        type: useType,
        order: order,
        chapterId: chapterId,
        requestId: requestId,
        storageChapterId: storageChapterId,
        logicalKey: logicalKey,
        chapterExtern: chapterExtern,
        epsNumber: useEpsNumber,
        from: from,
        stringSelectCubit: stringSelectCubit,
      ),
    );
  }

  Future<void> selectExternalChapter(BuildContext context, String key) async {
    final session = externalSession;
    if (session == null) return;
    await _openExternalChapter(context, () => session.openChapter(key));
  }

  Future<void> _openExternalChapter(
    BuildContext context,
    Future<void> Function() open,
  ) async {
    final session = externalSession;
    final scope = '$from:$comicId:${session?.current.id ?? chapterId}';
    await guardReaderChapterNavigation(
      'openExternalChapter',
      open,
      isMounted: () => context.mounted,
      onLog: (op, error, stack) =>
          logger.w('$op failed: $error', stackTrace: stack),
      formatMessage: (_) => session?.collection.loadFailedLabel ?? '章节加载失败',
      onNotify: (message) => showErrorToast(message, context: context),
      notice: _noticeGuard,
      noticeScope: scope,
      succeeded: () => true,
    );
  }

  factory JumpChapter.create(
    ComicEntryType type,
    bool isVisible,
    dynamic comicInfo,
    int order,
    String chapterId,
    String requestId,
    String storageChapterId,
    String logicalKey,
    ChapterExtern chapterExtern,
    int totalChapterCount,
    String comicId,
    String from,
  ) {
    final chapters = resolveUnifiedComicChapters(comicInfo, from);

    var resolvedEntryType = type;
    if (resolvedEntryType == ComicEntryType.historyAndDownload) {
      resolvedEntryType = ComicEntryType.download;
    }
    if (resolvedEntryType == ComicEntryType.history) {
      resolvedEntryType = ComicEntryType.normal;
    }

    const adapter = DownloadChapterAdapter();
    const matcher = DownloadChapterMatcher();
    final downloadChapters = chapters.map(adapter.fromChapterRef).toList();

    // 定位当前章节：优先用 chapterId / logicalKey / requestId，再按 order。
    final target = _firstNonEmpty([logicalKey, chapterId, requestId]);
    DownloadChapter? current;
    if (target != null && target.isNotEmpty) {
      current = matcher.find(downloadChapters, target);
    }
    current ??= matcher.findByOrder(downloadChapters, order);

    bool havePrev = true;
    bool haveNext = true;
    if (chapters.isEmpty || current == null) {
      havePrev = false;
      haveNext = false;
    } else {
      final chapterIndex = downloadChapters.indexWhere(
        (chapter) => chapter.id == current!.id,
      );
      if (chapterIndex <= 0) {
        havePrev = false;
      }
      if (chapterIndex < 0 || chapterIndex >= chapters.length - 1) {
        haveNext = false;
      }
    }

    return JumpChapter._(
      haveNext: haveNext,
      havePrev: havePrev,
      currentChapterIndex: current?.order ?? order,
      from: from,
      chapters: chapters,
      order: current?.order ?? order,
      chapterId: current?.id ?? chapterId,
      requestId: current?.effectiveRequestId ?? requestId,
      storageChapterId: current?.effectiveStorageId ?? storageChapterId,
      logicalKey: current?.id ?? logicalKey,
      chapterExtern: ChapterExtern.from(
        chapterExtern.isNotEmpty
            ? chapterExtern
            : (current?.extern ?? const <String, dynamic>{}),
      ),
      comicInfo: comicInfo,
      comicId: comicId,
      resolvedEntryType: resolvedEntryType,
      totalChapterCount: totalChapterCount,
    );
  }

  bool _matchesCurrentChapter(UnifiedComicChapterRef chapter) {
    const adapter = DownloadChapterAdapter();
    const matcher = DownloadChapterMatcher();
    final candidate = adapter.fromChapterRef(chapter);
    // 当前章节标识可能来自 logicalKey / chapterId / requestId，
    // 取最可靠的一个作为匹配 target。
    final target = _firstNonEmpty([logicalKey, chapterId, requestId]);
    if (target == null || target.isEmpty) {
      return false;
    }
    return matcher.matches(candidate, target);
  }

  static String? _firstNonEmpty(List<String> values) {
    for (final value in values) {
      if (value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// 用于章节选择对话框定位初始滚动位置
  int currentChapterIndexIn(List<UnifiedComicChapterRef> refs) =>
      refs.indexWhere(_matchesCurrentChapter);
}
