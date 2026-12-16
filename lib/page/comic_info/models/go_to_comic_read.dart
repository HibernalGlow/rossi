import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/adapters/download_chapter_matcher.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/page/comic_read/type/chapter_extern.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/config/router/router.gr.dart' show ComicReadRoute;

import 'package:zephyr/page/comic_info/models/read_launch_adapter.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/widgets/toast.dart';

Future<void> goToComicRead(
  BuildContext context,
  String comicId,
  ComicEntryType type,
  dynamic allInfo,
  String from,
) async {
  try {
    await _goToComicRead(context, comicId, type, allInfo, from);
  } catch (e) {
    // 插件详情数据异常时不要让点击无反应，也不要冒到 FlutterError。
    logger.e(e);
    showErrorToast(e.toString());
  }
}

Future<void> _goToComicRead(
  BuildContext context,
  String comicId,
  ComicEntryType type,
  dynamic allInfo,
  String from,
) async {
  final isDownload =
      type == ComicEntryType.download ||
      type == ComicEntryType.historyAndDownload;
  final historyForChapter = await database.histories.getByKey('$from:$comicId');
  final downloadService = DownloadServiceManager.instance;
  DownloadChapter? chapter;
  int? downloadChapterCount;
  if (isDownload && allInfo is UnifiedComicDownload) {
    // 下载入口：章节解析全部在 worker isolate，命中逻辑与 _resolveChapter 一致。
    final lookup = await downloadService.lookupDownloadedChapter(
      from: from,
      comicId: comicId,
      chapterKeys: <String>[historyForChapter?.chapterId ?? ''],
      order: historyForChapter?.chapterOrder ?? 0,
      fallbackFirst: true,
    );
    chapter = lookup.chapter;
    downloadChapterCount = lookup.chapterCount;
  } else {
    chapter = _resolveChapter(allInfo, from, historyForChapter);
  }

  // 在线入口统一查库：目标章节已下载则直接读本地，不再看来源 type。
  dynamic readInfo = allInfo;
  var readIsDownload = isDownload;
  var readComicId = '';
  DownloadChapter? readChapter = chapter;
  var readEpsCount = 0;
  if (!isDownload && chapter != null) {
    final lookup = await downloadService.lookupDownloadedChapter(
      from: from,
      comicId: comicId,
      chapterKeys: <String>[chapter.id, chapter.effectiveRequestId],
      includeRecord: true,
    );
    final local = lookup.chapter;
    final record = lookup.record;
    if (local != null && record != null) {
      readInfo = record;
      readIsDownload = true;
      readComicId = record.comicId;
      readChapter = local;
      readEpsCount = lookup.chapterCount;
    }
  }
  if (!readIsDownload) {
    readEpsCount = resolveReadEpsCount(allInfo, from, isDownload: false);
    readComicId = resolveReadComicId(allInfo, from, isDownload: false);
  } else if (readInfo == allInfo) {
    readEpsCount =
        downloadChapterCount ??
        resolveReadEpsCount(allInfo, from, isDownload: true);
    readComicId = resolveReadComicId(allInfo, from, isDownload: true);
  }
  if (!context.mounted) return;
  final hasHistory = context.read<StringSelectCubit>().state.isNotEmpty;

  final typeVal = hasHistory
      ? (readIsDownload
            ? ComicEntryType.historyAndDownload
            : ComicEntryType.history)
      : (readIsDownload ? ComicEntryType.download : ComicEntryType.normal);
  final orderVal = readChapter?.order ?? _resolveInitialOrder(readInfo, from);

  context.pushRoute(
    ComicReadRoute(
      comicId: readComicId,
      order: orderVal,
      chapterId: readChapter?.id ?? '',
      requestId: readChapter?.effectiveRequestId ?? '',
      storageChapterId: readChapter?.storageId ?? '',
      logicalKey: readChapter?.id ?? '',
      chapterExtern: ChapterExtern.from(
        readChapter?.extern ?? const <String, dynamic>{},
      ),
      epsNumber: readEpsCount,
      from: from,
      type: typeVal,
      comicInfo: readInfo,
      stringSelectCubit: context.read<StringSelectCubit>(),
    ),
  );
}

DownloadChapter? _resolveChapter(
  dynamic allInfo,
  String from,
  UnifiedComicHistory? history,
) {
  final chapterRefs = resolveUnifiedComicChapters(allInfo, from);
  if (chapterRefs.isEmpty) {
    return null;
  }

  const adapter = DownloadChapterAdapter();
  const matcher = DownloadChapterMatcher();
  final chapters = chapterRefs.map(adapter.fromChapterRef).toList();

  if (history != null) {
    // 优先按 history.chapterId 匹配（可能是 logicalKey / id / requestId）。
    final chapterId = (history.chapterId).trim();
    if (chapterId.isNotEmpty) {
      final matched = matcher.find(chapters, chapterId);
      if (matched != null) {
        return matched;
      }
    }

    // 再按 history.chapterOrder 匹配。
    if (history.chapterOrder > 0) {
      final matched = matcher.findByOrder(chapters, history.chapterOrder);
      if (matched != null) {
        return matched;
      }
    }

    // 兼容老数据：chapterOrder 曾经被当 chapterId 用。
    final matched = matcher.find(chapters, history.chapterOrder.toString());
    if (matched != null) {
      return matched;
    }
  }

  return chapters.first;
}

int _resolveInitialOrder(dynamic allInfo, String from) {
  final chapters = resolveUnifiedComicChapters(allInfo, from);
  if (chapters.isEmpty) {
    return 1;
  }
  return chapters.first.order;
}
