import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/sync/comic_sync_core.dart';
import 'package:zephyr/network/sync/sync_device_id.dart';
import 'package:zephyr/object_box/model.dart';

import '../../test_helper.dart';

/// 内存版同步远端：按路径保存字节，md5 可单独篡改。
class _MemoryAdapter implements ComicSyncRemoteAdapter {
  final Map<String, List<int>> files = <String, List<int>>{};
  String md5 = '';

  @override
  Future<void> testConnection() async {}

  @override
  Future<void> ensureRemoteReady() async {}

  @override
  Future<String> downloadRemoteMd5() async => md5;

  @override
  Future<void> uploadRemoteMd5(String value) async {
    md5 = value;
  }

  @override
  Future<List<String>> listRemoteDataFiles() async => files.keys.toList();

  @override
  Future<List<int>> downloadRemoteFile(String remotePath) async =>
      files[remotePath]!;

  @override
  Future<void> uploadRemoteFile(
    String remotePath,
    List<int> data, {
    String? contentType,
  }) async {
    final normalized = remotePath.startsWith('/')
        ? remotePath
        : '/Breeze_v1/$remotePath';
    files[normalized] = List<int>.of(data);
  }

  @override
  Future<void> deleteRemoteFiles(List<String> remotePaths) async {
    for (final path in remotePaths) {
      files.remove(path);
    }
  }
}

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  setUp(() async {
    syncDeviceId = 'device_local';
    await _clearLocalComicData();
  });

  Future<List<int>> buildPayloadBytes({
    required List<Map<String, dynamic>> favorites,
  }) {
    return ComicSyncCore.encodeEncryptedPayload(
      utf8.encode(
        jsonEncode(<String, dynamic>{
          'version': syncDataVersion,
          'favorites': favorites,
          'histories': const <Map<String, dynamic>>[],
          'follows': const <Map<String, dynamic>>[],
          'folders': const <Map<String, dynamic>>[],
          'links': const <Map<String, dynamic>>[],
          'searchSubscriptions': const <Map<String, dynamic>>[],
          'readPreferences': const <Map<String, dynamic>>[],
          'readChapters': const <Map<String, dynamic>>[],
        }),
      ),
      passphrase: '',
    );
  }

  test('本机上传后新设备下载可恢复收藏', () async {
    final adapter = _MemoryAdapter();
    final favorite = createTestFavorite('test:roundtrip');
    await database.favorites.put(favorite);
    await database.links.put(
      ComicLink(
        uniqueKey: '${favorite.uniqueKey}||favorite',
        comicUniqueKey: favorite.uniqueKey,
        folderSyncId: null,
        typeData: 'favorite',
        versionVector: const <String, int>{'device_local': 1},
        createdAt: favorite.createdAt.millisecondsSinceEpoch,
        updatedAt: favorite.updatedAt.millisecondsSinceEpoch,
      ),
    );

    await uploadComicData(adapter, passphrase: '');
    await _clearLocalComicData();

    expect(await downloadComicData(adapter, passphrase: ''), isTrue);
    expect(
      (await database.favorites.getAll()).single.uniqueKey,
      favorite.uniqueKey,
    );
    expect(
      (await database.links.getAll()).single.comicUniqueKey,
      favorite.uniqueKey,
    );
  });

  test('comic.md5 缺失时仍能下载并合并可解密的最新数据', () async {
    final adapter = _MemoryAdapter();
    final favorite = createTestFavorite('test:missing-md5');
    adapter.files['/Breeze_v1/comic_100.bin'] = await buildPayloadBytes(
      favorites: [favorite.toJson()],
    );
    adapter.md5 = '';

    expect(await downloadComicData(adapter, passphrase: ''), isTrue);
    expect(
      (await database.favorites.getAll()).single.uniqueKey,
      favorite.uniqueKey,
    );
  });

  test('md5 指向不存在的文件时回退到可解密的历史数据文件', () async {
    final adapter = _MemoryAdapter();
    final favorite = createTestFavorite('test:stale-md5');
    adapter.files['/Breeze_v1/comic_200.bin'] = const <int>[1, 2, 3, 4];
    adapter.files['/Breeze_v1/comic_100.bin'] = await buildPayloadBytes(
      favorites: [favorite.toJson()],
    );
    adapter.md5 = '00000000000000000000000000000000';

    expect(await downloadComicData(adapter, passphrase: ''), isTrue);
    expect(
      (await database.favorites.getAll()).single.uniqueKey,
      favorite.uniqueKey,
    );
  });

  test('云端没有漫画数据时下载返回 false 且不改动本机', () async {
    final adapter = _MemoryAdapter();
    final favorite = createTestFavorite('test:local');
    await database.favorites.put(favorite);

    expect(await downloadComicData(adapter, passphrase: ''), isFalse);
    expect(
      (await database.favorites.getAll()).single.uniqueKey,
      favorite.uniqueKey,
    );
  });

  test('自动同步合并云端数据时返回 true，md5 相同时返回 false', () async {
    final adapter = _MemoryAdapter();
    final favorite = createTestFavorite('test:auto-sync');
    adapter.files['/Breeze_v1/comic_100.bin'] = await buildPayloadBytes(
      favorites: [favorite.toJson()],
    );
    adapter.md5 = ComicSyncCore.calculateMd5(
      adapter.files['/Breeze_v1/comic_100.bin']!,
    );

    expect(await runComicSync(adapter, passphrase: ''), isTrue);
    expect(
      (await database.favorites.getAll()).single.uniqueKey,
      favorite.uniqueKey,
    );

    final localPayload = await ComicSyncCore.buildCompressedPayload();
    adapter.md5 = ComicSyncCore.calculateMd5(localPayload);
    expect(await runComicSync(adapter, passphrase: ''), isFalse);
  });
}

Future<void> _clearLocalComicData() {
  return database.replaceSyncedComicData(
    favorites: const <UnifiedComicFavorite>[],
    histories: const <UnifiedComicHistory>[],
    follows: const <ComicFollow>[],
    searchSubscriptions: const <SearchSubscription>[],
    readPreferences: const <ComicReadPreference>[],
    readChapters: const <ComicReadChapter>[],
    folders: const <ComicFolder>[],
    links: const <ComicLink>[],
  );
}
