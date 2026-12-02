import 'dart:convert';
import 'dart:io';

import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/workspace/model/bookmark_library_portable.dart';

/// 书签库的落盘与合并。
///
/// 编解码与合并决策都在 [bookmark_library_portable] 里（纯 Dart，可 `dart run`
/// 断言），这一层只负责把它翻译成 ObjectBox 的读写。
class BookmarkLibraryService {
  /// 导出用的当前书签库。软删掉的不导出 —— 那是「已经取消收藏」，
  /// 不是「暂时藏起来」。
  static Future<List<BookmarkLibraryItem>> collect() async {
    final favorites = await database.favorites.listActive();
    favorites.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final folders = <String, ComicFolder>{
      for (final folder in await ComicFolderService.listAllFolders(
        ComicFolderType.favorite,
      ))
        folder.syncId: folder,
    };
    final result = <BookmarkLibraryItem>[];
    for (final favorite in favorites) {
      result.add(await _itemOf(favorite, folders: folders));
    }
    return result;
  }

  static Future<BookmarkLibraryItem> _itemOf(
    UnifiedComicFavorite favorite, {
    required Map<String, ComicFolder> folders,
  }) async {
    final links = await ComicLinkService.linksOfComic(
      favorite.uniqueKey,
      ComicFolderType.favorite,
    );
    return BookmarkLibraryItem(
      uniqueKey: favorite.uniqueKey,
      source: favorite.source,
      comicId: favorite.comicId,
      title: favorite.title,
      description: favorite.description,
      cover: jsonEncode(favorite.cover.toJson()),
      creator: jsonEncode(favorite.creator.toJson()),
      titleMeta: jsonEncode(favorite.titleMeta.map((e) => e.toJson()).toList()),
      metadata: jsonEncode(favorite.metadata.map((e) => e.toJson()).toList()),
      createdAt: favorite.createdAt,
      updatedAt: favorite.updatedAt,
      lists: [
        for (final link in links)
          if (link.folderSyncId != null) _pathOf(link.folderSyncId!, folders),
      ],
    );
  }

  static String _pathOf(String syncId, Map<String, ComicFolder> folders) {
    final folder = folders[syncId];
    if (folder == null) return '';
    return ComicFolderService.folderPath(folder, syncIdMap: folders);
  }

  /// 本地库里这些键的状态：值 = 是否已被软删。不在字典里 = 没有这条。
  static Future<Map<String, bool>> localStateOf(Iterable<String> keys) async {
    final result = <String, bool>{};
    for (final key in keys.toSet()) {
      final found = await database.favorites.getByKey(key);
      if (found != null) result[key] = found.deleted;
    }
    return result;
  }

  /// 读文件并定出合并计划，**不写库**。
  static Future<BookmarkMergePlan> planFromFile(String path) async {
    final raw = await File(path).readAsString();
    final parsed = parseBookmarkLibrary(raw);
    return planBookmarkImport(
      items: parsed.items,
      localState: await localStateOf(
        parsed.items.map((item) => item.uniqueKey),
      ),
      rejected: parsed.rejected,
    );
  }

  static Future<void> applyPlan(BookmarkMergePlan plan) async {
    for (final decision in plan.decisions) {
      if (decision.action == BookmarkMergeAction.duplicate) continue;
      await _write(decision.item);
    }
  }

  static Future<BookmarkMergePlan> importFrom(String path) async {
    final plan = await planFromFile(path);
    await applyPlan(plan);
    return plan;
  }

  static Future<void> _write(BookmarkLibraryItem item) async {
    final now = DateTime.now().toUtc();
    final existing = await database.favorites.getByKey(item.uniqueKey);

    await database.favorites.put(
      UnifiedComicFavorite(
        id: existing?.id ?? 0,
        uniqueKey: item.uniqueKey,
        source: item.source,
        comicId: item.comicId,
        title: item.title,
        description: item.description,
        cover: comicImageFromField(item.cover),
        creator: creatorFromField(item.creator),
        titleMeta: comicTitleMetaFromField(item.titleMeta),
        metadata: comicMetadataFromField(item.metadata),
        createdAt: existing?.createdAt ?? item.createdAt ?? now,
        updatedAt: now,
        deleted: false,
        schemaVersion: 2,
      ),
    );

    await ComicLinkService.addComic(
      item.uniqueKey,
      null,
      ComicFolderType.favorite,
    );
    for (final listPath in item.lists) {
      final resolved = await _ensureFolderPath(listPath);
      if (resolved != null) {
        await ComicLinkService.addComic(
          item.uniqueKey,
          resolved,
          ComicFolderType.favorite,
        );
      }
    }
  }

  /// 按路径把缺失的书签列表建出来（逐级）。返回最终可用的路径，
  /// 名称非法建不出来时退回上一级而不是丢掉整条归属。
  static Future<String?> _ensureFolderPath(String path) async {
    final segments = path
        .split('/')
        .map((segment) => segment.trim())
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (segments.isEmpty) return null;

    var current = kComicFolderRootPath;
    for (final name in segments) {
      final target = current == kComicFolderRootPath
          ? '/$name'
          : '$current/$name';
      if (await ComicFolderService.folderName(
            target,
            ComicFolderType.favorite,
          ) ==
          null) {
        try {
          await ComicFolderService.createFolder(
            current,
            name,
            ComicFolderType.favorite,
          );
        } on StateError {
          // 同名已存在（并发导入或墓碑复活），继续往下走。
        } catch (e) {
          logger.w('书签列表建不出来，挂在上一级: $target — $e');
          return current;
        }
      }
      current = target;
    }
    return current;
  }

  // ── 书签列表（ComicFolder / ComicLink） ───────────────────────────────────

  static Future<List<ComicFolder>> lists() =>
      ComicFolderService.listChildFolders(
        kComicFolderRootPath,
        ComicFolderType.favorite,
      );

  /// [lists] 那一集的变更流：新建 / 重命名 / 删除（无论从哪儿发起）都会推一次事件。
  ///
  /// # 为什么面板需要它
  ///
  /// 书签面板是**常驻**的（切面板走 `RetainedPanelSwitcher`，State 不重建），
  /// 而书架页的「收藏」模式（`folder_shelf_bloc.dart` 里 `ShelfPageMode.favorite`
  /// 那一支）同样会 `ComicFolderService.createFolder`。只在 `initState` 读一次的
  /// 写法，让别处新建的列表永远进不了这条分类轨 —— 用户看到的就是「tab 少了」。
  ///
  /// # 为什么用查询条件而不是 `Box.watcherStream`
  ///
  /// objectbox 5.3 的 `Box` 上**没有**变更流，只有 `QueryAsBuilder.watch()`；
  /// 这条流的过滤条件与 [lists]（= `listChildFolders(root, favorite)`）逐条对齐：
  /// 根下（`parentSyncId` 为空）、未删除、`typeData == favorite`。事件只当触发器
  /// 用，内容仍由 [lists] 重读 —— 排序口径留在服务侧那一份，不在这里再排一次。
  static Stream<void> watchListsChanged() {
    return database.changes
        .where((tables) => tables.contains('ComicFolder'))
        .map((_) {});
  }

  static Future<void> createList(String name) =>
      ComicFolderService.createFolder(
        kComicFolderRootPath,
        name,
        ComicFolderType.favorite,
      );

  static Future<void> renameList(String path, String name) =>
      ComicFolderService.renameFolder(path, name, ComicFolderType.favorite);

  /// 删除列表本身，列表里的书签**不跟着取消收藏** —— 它们回到未分类。
  static Future<void> deleteList(String path) async {
    final members = await ComicLinkService.listLinks(
      path,
      ComicFolderType.favorite,
    );
    for (final member in members) {
      await ComicLinkService.addComic(
        member.comicUniqueKey,
        kComicFolderRootPath,
        ComicFolderType.favorite,
      );
    }
    await ComicFolderService.deleteFolder(path, ComicFolderType.favorite);
  }

  /// 某个列表的成员键。传 [kComicFolderRootPath] 即「未分类」。
  static Future<Set<String>> membersOf(String path) async {
    final links = await ComicLinkService.listLinks(
      path,
      ComicFolderType.favorite,
    );
    return {for (final link in links) link.comicUniqueKey};
  }
}
