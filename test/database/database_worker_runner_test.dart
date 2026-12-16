import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';

import '../test_helper.dart';

/// `Database` 的 isolate / worker runner：门面在目标 isolate 内重建，
/// 调用方只传纯数据闭包。
void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  test('runInWorkerWithDb 在 worker 池内重建门面并读库', () async {
    await database.favorites.put(createTestFavorite('test:worker'));

    final title = await database.runInWorkerWithDb(
      (db) async => (await db.favorites.getByKey('test:worker'))?.title,
    );
    expect(title, 'Test Comic test:worker');
  });

  test('runInIsolateWithDb 在后台 isolate 内重建门面并读库', () async {
    await database.favorites.put(createTestFavorite('test:isolate'));

    final count = await database.runInIsolateWithDb(
      (db) => db.favorites.count(),
    );
    expect(count, 1);
  });

  test('void 任务经 worker 池完成，写入对调用方可见', () async {
    await database.runInWorkerWithDb(
      (db) => db.favorites.put(createTestFavorite('test:void')),
    );

    expect(await database.favorites.getByKey('test:void'), isNotNull);
  });
}
