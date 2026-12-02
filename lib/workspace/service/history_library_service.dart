import 'dart:convert';
import 'dart:io';

import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/workspace/model/history_library_portable.dart';

/// 阅读历史库的落盘与合并（基于 SQLite）。
class HistoryLibraryService {
  /// 导出用的当前历史库。软删掉的不导出。
  static Future<List<HistoryLibraryItem>> collect() async {
    final histories = await database.histories.listActive();
    histories.sort((a, b) => b.lastReadAt.compareTo(a.lastReadAt));
    return [for (final history in histories) _itemOf(history)];
  }

  static HistoryLibraryItem _itemOf(UnifiedComicHistory history) {
    return HistoryLibraryItem(
      uniqueKey: history.uniqueKey,
      source: history.source,
      comicId: history.comicId,
      title: history.title,
      description: history.description,
      cover: jsonEncode(history.cover.toJson()),
      creator: jsonEncode(history.creator.toJson()),
      titleMeta: jsonEncode(history.titleMeta.map((e) => e.toJson()).toList()),
      metadata: jsonEncode(history.metadata.map((e) => e.toJson()).toList()),
      chapterId: history.chapterId,
      chapterTitle: history.chapterTitle,
      chapterOrder: history.chapterOrder,
      pageIndex: history.pageIndex,
      createdAt: history.createdAt,
      lastReadAt: history.lastReadAt,
      updatedAt: history.updatedAt,
    );
  }

  /// 本地库里这些键的现状。不在字典里 = 本地根本没有。
  static Future<Map<String, HistoryLocalState?>> localStateOf(
    Iterable<String> keys,
  ) async {
    final result = <String, HistoryLocalState?>{};
    for (final key in keys.toSet()) {
      final found = await database.histories.getByKey(key);
      if (found != null) {
        result[key] = HistoryLocalState(
          deleted: found.deleted,
          lastReadAt: found.lastReadAt,
        );
      }
    }
    return result;
  }

  /// 读文件并定出合并计划，**不写库**。
  static Future<HistoryMergePlan> planFromFile(String path) async {
    final raw = await File(path).readAsString();
    final parsed = parseHistoryLibrary(raw);
    return planHistoryImport(
      items: parsed.items,
      localState: await localStateOf(
        parsed.items.map((item) => item.uniqueKey),
      ),
      rejected: parsed.rejected,
    );
  }

  /// 落库。**只写该写的，一条也不删**。
  static Future<void> applyPlan(HistoryMergePlan plan) async {
    for (final decision in plan.decisions) {
      switch (decision.action) {
        case HistoryMergeAction.add:
        case HistoryMergeAction.revive:
        case HistoryMergeAction.overwrite:
          await _write(decision.item);
        case HistoryMergeAction.stale:
        case HistoryMergeAction.duplicate:
          break;
      }
    }
  }

  static Future<HistoryMergePlan> importFrom(String path) async {
    final plan = await planFromFile(path);
    await applyPlan(plan);
    return plan;
  }

  static Future<void> _write(HistoryLibraryItem item) async {
    final now = DateTime.now().toUtc();
    final existing = await database.histories.getByKey(item.uniqueKey);
    final cover = comicImageFromField(item.cover);
    final creator = creatorFromField(item.creator);
    final titleMeta = comicTitleMetaFromField(item.titleMeta);
    final metadata = comicMetadataFromField(item.metadata);

    final entity =
        existing ??
        UnifiedComicHistory(
          uniqueKey: item.uniqueKey,
          source: item.source,
          comicId: item.comicId,
          title: item.title,
          description: item.description,
          cover: cover,
          creator: creator,
          titleMeta: titleMeta,
          metadata: metadata,
          chapterId: item.chapterId,
          chapterTitle: item.chapterTitle,
          chapterOrder: item.chapterOrder,
          pageIndex: item.pageIndex,
          createdAt: item.createdAt ?? now,
          lastReadAt: item.lastReadAt ?? now,
          updatedAt: now,
          deleted: false,
          schemaVersion: 2,
        );

    entity
      ..source = item.source
      ..comicId = item.comicId
      ..title = item.title
      ..description = item.description
      ..cover = cover
      ..creator = creator
      ..titleMeta = titleMeta
      ..metadata = metadata
      ..chapterId = item.chapterId
      ..chapterTitle = item.chapterTitle
      ..chapterOrder = item.chapterOrder
      ..pageIndex = item.pageIndex
      ..lastReadAt = item.lastReadAt ?? now
      ..updatedAt = now
      ..deleted = false;

    await database.histories.put(entity);
  }
}
