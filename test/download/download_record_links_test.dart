import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';

import '../test_helper.dart';

/// 下载记录 + 目标文件夹链接的原子落库。
///
/// 关键不变量：
/// - 没指定目标文件夹时不得凭空多出链接，但也不能让下载记录没有归属；
/// - 指定子文件夹时**不能**顺手再补一条根目录链接，否则用户在子文件夹里
///   下载的漫画会同时出现在下载书架根目录。
void main() {
  setUp(TestDatabaseHelper.setUpTestDatabase);
  tearDown(TestDatabaseHelper.tearDownTestDatabase);

  Future<String?> createDownloadFolder(
    String name, {
    String parent = '',
  }) async {
    final folder = await ComicFolderService.createFolder(
      parent,
      name,
      ComicFolderType.download,
    );
    return ComicFolderService.folderSyncIdByPath(
      ComicFolderService.folderPath(folder, syncIdMap: {folder.syncId: folder}),
      ComicFolderType.download,
    );
  }

  Future<List<ComicLink>> activeLinks(String comicKey) {
    return database.links.listActiveByComic(comicKey, 'download');
  }

  Future<void> saveRecord(
    String comicKey, {
    required List<String?> targetFolderSyncIds,
  }) async {
    // 真实流程里调用方会带上已有记录的 id；否则 put 会当成新行插入并撞
    // uniqueKey 约束（与 saveDownloadRecordWithRootLink 的语义一致）。
    final existing = await database.downloads.getByKey(comicKey);
    final record = createTestDownload(comicKey);
    if (existing != null) record.id = existing.id;
    await database.downloadTasks.saveDownloadRecordWithLinks(
      record: record,
      linkComicKey: comicKey,
      targetFolderSyncIds: targetFolderSyncIds,
      deviceId: 'test_device',
    );
  }

  test('未指定目标文件夹且没有链接：补一条根目录链接', () async {
    await saveRecord('test:1', targetFolderSyncIds: const <String?>[]);

    final links = await activeLinks('test:1');
    expect(links.length, 1);
    expect(links.single.folderSyncId, isNull);
    expect(links.single.typeData, 'download');
    expect(links.single.uniqueKey, 'test:1||download');
    expect(await database.downloads.getByKey('test:1'), isNotNull);
  });

  test('未指定目标文件夹但已有链接：保持原样不重复写', () async {
    final folderSyncId = await createDownloadFolder('已存在');
    await saveRecord('test:1', targetFolderSyncIds: <String?>[folderSyncId]);
    final before = await activeLinks('test:1');

    await saveRecord('test:1', targetFolderSyncIds: const <String?>[]);

    final after = await activeLinks('test:1');
    expect(after.length, 1);
    expect(after.single.uniqueKey, before.single.uniqueKey);
    expect(after.single.folderSyncId, folderSyncId);
    // 没有顺手补根目录链接。
    expect(after.any((link) => link.folderSyncId == null), isFalse);
  });

  test('指定子文件夹：只建该文件夹链接，不补根目录', () async {
    final folderSyncId = await createDownloadFolder('下载中');
    expect(folderSyncId, isNotNull);

    await saveRecord('test:1', targetFolderSyncIds: <String?>[folderSyncId]);

    final links = await activeLinks('test:1');
    expect(links.length, 1);
    expect(links.single.folderSyncId, folderSyncId);
    expect(links.single.uniqueKey, 'test:1|$folderSyncId|download');
  });

  test('根目录（null syncId）与子文件夹可同时存在', () async {
    final folderSyncId = await createDownloadFolder('下载中');

    await saveRecord(
      'test:1',
      targetFolderSyncIds: <String?>[null, folderSyncId],
    );

    final links = await activeLinks('test:1');
    expect(links.length, 2);
    expect(
      links.map((link) => link.folderSyncId ?? ''),
      containsAll(['', folderSyncId!]),
    );
  });

  test('墓碑链接会被复活而不是新建', () async {
    final folder = await ComicFolderService.createFolder(
      '',
      '旧文件夹',
      ComicFolderType.download,
    );
    final path = ComicFolderService.folderPath(
      folder,
      syncIdMap: {folder.syncId: folder},
    );

    // 先写入链接，再软删除成墓碑。
    await saveRecord('test:1', targetFolderSyncIds: <String?>[folder.syncId]);
    final original = (await activeLinks('test:1')).single;
    original
      ..deletedAt = DateTime.now().toUtc().millisecondsSinceEpoch
      ..updatedAt = DateTime.now().toUtc().millisecondsSinceEpoch;
    await database.links.put(original);
    expect(await activeLinks('test:1'), isEmpty);

    await saveRecord('test:1', targetFolderSyncIds: <String?>[folder.syncId]);

    final revived = await activeLinks('test:1');
    expect(revived.length, 1);
    expect(revived.single.id, original.id);
    expect(revived.single.deletedAt, isNull);
    // 复活后仍指向同一个路径（目录没被改坏）。
    expect(revived.single.folderSyncId, folder.syncId);
    expect(
      await ComicFolderService.folderSyncIdByPath(
        path,
        ComicFolderType.download,
      ),
      folder.syncId,
    );
  });
}
