import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';

int _columnCountFor(double width, BookshelfCoverSize size) {
  final delegate = buildComicSimplifyEntryGridDelegate(
    coverScale: BookshelfSettingState(coverSize: size).coverScale,
  );
  final layout =
      delegate.getLayout(
            SliverConstraints(
              axisDirection: AxisDirection.down,
              growthDirection: GrowthDirection.forward,
              userScrollDirection: ScrollDirection.idle,
              scrollOffset: 0,
              precedingScrollExtent: 0,
              overlap: 0,
              remainingPaintExtent: 600,
              crossAxisExtent: width,
              crossAxisDirection: AxisDirection.right,
              viewportMainAxisExtent: 600,
              remainingCacheExtent: 600,
              cacheOrigin: 0,
            ),
          )
          as SliverGridRegularTileLayout;
  return layout.crossAxisCount;
}

void main() {
  test('旧的设置 JSON 缺少 coverSize 时回退标准档位', () {
    final restored = BookshelfSettingState.fromJson(<String, dynamic>{
      'favoriteSort': 'da',
    });

    expect(restored.coverSize, BookshelfCoverSize.standard);
    expect(restored.coverScale, 1);
  });

  test('coverSize 可 JSON 往返', () {
    for (final size in BookshelfCoverSize.values) {
      final restored = BookshelfSettingState.fromJson(
        BookshelfSettingState(coverSize: size).toJson(),
      );
      expect(restored.coverSize, size);
    }
  });

  test('紧凑档位在固定宽度下显示更多列，大档位更少', () {
    for (final width in <double>[500, 780]) {
      final compact = _columnCountFor(width, BookshelfCoverSize.compact);
      final standard = _columnCountFor(width, BookshelfCoverSize.standard);
      final large = _columnCountFor(width, BookshelfCoverSize.large);

      expect(compact, greaterThan(standard));
      expect(large, lessThan(standard));
    }
  });
}
