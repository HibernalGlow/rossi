import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/provider/favorite_keys_provider.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

import '../test_helper.dart';

Future<void> _waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('等待收藏键更新超时');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  setUpAll(() async {
    await initRustLib(silent: true);
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  test('listActiveKeys 只返回未删除收藏', () async {
    await database.favorites.put(createTestFavorite('plugin-a:1'));
    await database.favorites.put(createTestFavorite('plugin-a:2'));
    await database.favorites.put(createTestFavorite('plugin-a:3'));
    await database.favorites.markDeletedByKey('plugin-a:2');

    final keys = await database.favorites.listActiveKeys();

    expect(keys, unorderedEquals(<String>['plugin-a:1', 'plugin-a:3']));
  });

  test('watchActiveKeys 先发快照，再跟随表变更', () async {
    final events = <Set<String>>[];
    final subscription = database.favorites.watchActiveKeys().listen(
      events.add,
    );
    addTearDown(subscription.cancel);

    await _waitFor(() => events.isNotEmpty);
    expect(events.last, isEmpty);

    await database.favorites.put(createTestFavorite('plugin-b:1'));
    await _waitFor(() => events.last.contains('plugin-b:1'));

    await database.favorites.markDeletedByKey('plugin-b:1');
    await _waitFor(() => !events.last.contains('plugin-b:1'));
  });

  test('favoriteKeysProvider 初始加载并跟随收藏增删', () async {
    await database.favorites.put(createTestFavorite('plugin-c:1'));

    final container = ProviderContainer.test();
    final subscription = container.listen(favoriteKeysProvider, (_, _) {});
    addTearDown(subscription.close);

    await _waitFor(
      () => containsFavoriteKey(
        container.read(favoriteKeysProvider),
        'plugin-c',
        '1',
      ),
    );
    expect(
      containsFavoriteKey(
        container.read(favoriteKeysProvider),
        'plugin-c',
        '2',
      ),
      isFalse,
    );

    await database.favorites.put(createTestFavorite('plugin-c:2'));
    await _waitFor(
      () => containsFavoriteKey(
        container.read(favoriteKeysProvider),
        'plugin-c',
        '2',
      ),
    );

    await database.favorites.markDeletedByKey('plugin-c:1');
    await _waitFor(
      () => !containsFavoriteKey(
        container.read(favoriteKeysProvider),
        'plugin-c',
        '1',
      ),
    );
  });
}
