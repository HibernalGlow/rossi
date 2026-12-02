import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/bookshelf/service/bookshelf_grid_preference.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    BookshelfGridPreference.resetForTest();
  });

  test('只接受 2-5 列，其余视为自适应', () {
    for (final value in <int>[-1, 0, 1, 6, 99]) {
      expect(BookshelfGridPreference.normalize(value), 0);
    }
    for (final value in <int>[2, 3, 4, 5]) {
      expect(BookshelfGridPreference.normalize(value), value);
    }
  });

  test('从 SharedPreferences 读取存档列数', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'bookshelf_grid_columns': 5,
    });

    await BookshelfGridPreference.ensureLoaded();

    expect(BookshelfGridPreference.columns.value, 5);
    expect(BookshelfGridPreference.customColumns, 5);
  });

  test('存档值非法时回退自适应', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'bookshelf_grid_columns': 9,
    });

    await BookshelfGridPreference.ensureLoaded();

    expect(BookshelfGridPreference.columns.value, 0);
    expect(BookshelfGridPreference.customColumns, isNull);
  });

  test('保存固定列数，选自动时清空存档', () async {
    final prefs = await SharedPreferences.getInstance();

    await BookshelfGridPreference.save(4);
    expect(BookshelfGridPreference.customColumns, 4);
    expect(prefs.getInt('bookshelf_grid_columns'), 4);

    await BookshelfGridPreference.save(0);
    expect(BookshelfGridPreference.customColumns, isNull);
    expect(prefs.getInt('bookshelf_grid_columns'), isNull);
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
