import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/models/collect_comic.dart';

import '../test_helper.dart';

NormalComicAllInfo _fakeNormalInfo(String comicId) {
  return NormalComicAllInfo(
    comicInfo: ComicInfo(
      id: comicId,
      title: 'title-$comicId',
      titleMeta: const [],
      description: '',
      cover: const ComicImage(id: 'c', url: 'u', name: 'n'),
      metadata: const [],
    ),
    eps: const [],
    recommend: const [],
  );
}

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  Future<String> folderPath(ComicFolder folder) async {
    final all = await database.folders.getAll();
    return ComicFolderService.folderPath(
      folder,
      syncIdMap: {for (final f in all) f.syncId: f},
    );
  }

  group('localComicFavoritePickerSelection', () {
    test('未收藏时默认勾选第一个目标（根目录）', () {
      expect(localComicFavoritePickerSelection(const {}), {
        kComicFolderRootPath,
      });
    });

    test('已有归属时保留原勾选不变', () {
      expect(localComicFavoritePickerSelection(const {'/f1', '/f2'}), {
        '/f1',
        '/f2',
      });
    });
  });

  group('setLocalComicFavoriteFolders', () {
    test('未收藏时长按建收藏并挂到所选文件夹，不只挂根目录', () async {
      const from = 'test';
      const comicId = 'c1';
      final folder = await ComicFolderService.createFolder(
        '',
        'f',
        ComicFolderType.favorite,
      );
      final path = await folderPath(folder);
      final normalInfo = _fakeNormalInfo(comicId);

      final result = await setLocalComicFavoriteFolders(
        from: from,
        normalInfo: normalInfo,
        targetPaths: {path},
      );

      expect(result, isTrue);
      expect(await isLocalComicCollected(from: from, comicId: comicId), isTrue);
      expect(
        await localComicFavoriteFolderPaths(from: from, comicId: comicId),
        {path},
      );
    });

    test('已收藏时重设为不相交文件夹：先加后删，本体不被误删', () async {
      const from = 'test';
      const comicId = 'c2';
      final f1 = await ComicFolderService.createFolder(
        '',
        'f1',
        ComicFolderType.favorite,
      );
      final f2 = await ComicFolderService.createFolder(
        '',
        'f2',
        ComicFolderType.favorite,
      );
      final p1 = await folderPath(f1);
      final p2 = await folderPath(f2);
      final normalInfo = _fakeNormalInfo(comicId);

      await setLocalComicFavoriteFolders(
        from: from,
        normalInfo: normalInfo,
        targetPaths: {p1},
      );
      final original = (await database.favorites.getByKey('test:c2'))!;
      await database.downloads.put(
        createTestDownload('test:c2')..titleOverride = 'custom',
      );
      await setLocalComicFavoriteFolders(
        from: from,
        normalInfo: normalInfo,
        targetPaths: {p2},
      );

      // 本体仍在：中间态不能触发“最后一个链接删除→本体标记删除”。
      final stored = await database.favorites.getByKey('test:c2');
      expect(stored, isNotNull);
      expect(stored!.deleted, isFalse);
      expect(stored.title, original.title);
      expect(stored.updatedAt, original.updatedAt);
      expect(
        await localComicFavoriteFolderPaths(from: from, comicId: comicId),
        {p2},
      );
      expect(
        (await ComicLinkService.linksOfComic(
          'test:c2',
          ComicFolderType.favorite,
        )).length,
        1,
      );
    });

    test('空集合不做任何改动', () async {
      const from = 'test';
      const comicId = 'c3';
      final folder = await ComicFolderService.createFolder(
        '',
        'f',
        ComicFolderType.favorite,
      );
      final path = await folderPath(folder);
      final normalInfo = _fakeNormalInfo(comicId);

      await setLocalComicFavoriteFolders(
        from: from,
        normalInfo: normalInfo,
        targetPaths: {path},
      );
      await setLocalComicFavoriteFolders(
        from: from,
        normalInfo: normalInfo,
        targetPaths: const {},
      );

      expect(await isLocalComicCollected(from: from, comicId: comicId), isTrue);
      expect(
        await localComicFavoriteFolderPaths(from: from, comicId: comicId),
        {path},
      );
    });
  });

  group('autoCloudCollectOnLocalFavorite 开关', () {
    test('默认关闭', () {
      expect(
        const GlobalSettingState().autoCloudCollectOnLocalFavorite,
        isFalse,
      );
    });

    test('旧版 JSON 缺字段回落 false，且往返保持', () {
      final restored = GlobalSettingState.fromJson(
        const GlobalSettingState().toJson()
          ..remove('autoCloudCollectOnLocalFavorite'),
      );
      expect(restored.autoCloudCollectOnLocalFavorite, isFalse);

      const enabled = GlobalSettingState(autoCloudCollectOnLocalFavorite: true);
      expect(
        GlobalSettingState.fromJson(enabled.toJson())
            .autoCloudCollectOnLocalFavorite,
        isTrue,
      );
    });
  });
}
