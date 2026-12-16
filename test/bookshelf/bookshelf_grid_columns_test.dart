import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalPreferenceStore> loadWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    LocalPreferenceStore.resetForTest();
    return LocalPreferenceStore.ensureLoaded();
  }

  test('只接受 2-5 列，其余视为自适应', () {
    for (final value in <int>[-1, 0, 1, 6, 99]) {
      expect(normalizeBookshelfGridColumns(value), 0);
    }
    for (final value in <int>[2, 3, 4, 5]) {
      expect(normalizeBookshelfGridColumns(value), value);
    }
  });

  test('旧键迁移后书架列数进入统一本机偏好', () async {
    final cubit = await loadWith(<String, Object>{'bookshelf_grid_columns': 5});

    expect(cubit.state.bookshelf.gridColumns, 5);
    expect(cubit.state.bookshelf.customGridColumns, 5);
    expect(
      (await SharedPreferences.getInstance()).containsKey(
        'bookshelf_grid_columns',
      ),
      isFalse,
    );
  });

  test('存档值非法时回退自适应', () async {
    final cubit = await loadWith(<String, Object>{'bookshelf_grid_columns': 9});

    expect(cubit.state.bookshelf.gridColumns, 0);
    expect(cubit.state.bookshelf.customGridColumns, isNull);
  });

  test('保存固定列数，选自动时归一化为自适应', () async {
    final cubit = await loadWith(<String, Object>{});

    await cubit.setBookshelfGridColumns(4);
    expect(cubit.state.bookshelf.customGridColumns, 4);

    await cubit.setBookshelfGridColumns(0);
    expect(cubit.state.bookshelf.gridColumns, 0);
    expect(cubit.state.bookshelf.customGridColumns, isNull);

    // 旧散落键不再被写入，统一 JSON 键才是唯一存储。
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('bookshelf_grid_columns'), isFalse);
    expect(prefs.getString(localPreferenceStoreKey), isNotNull);
  });

  test('固定列数使用 SliverGridDelegateWithFixedCrossAxisCount', () {
    for (final count in <int>[2, 3, 4, 5]) {
      final delegate = buildComicSimplifyEntryGridDelegate(
        crossAxisCount: count,
      );
      expect(delegate, isA<SliverGridDelegateWithFixedCrossAxisCount>());
      expect(
        (delegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount,
        count,
      );
    }
    expect(
      buildComicSimplifyEntryGridDelegate(),
      isA<SliverGridDelegateWithMaxCrossAxisExtent>(),
    );
  });
}
