import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_mapper.dart';

Map<String, dynamic> _comicItem({String? source}) {
  return <String, dynamic>{
    'source': ?source,
    'id': 'comic-1',
    'title': '漫画',
    'subtitle': '',
    'finished': false,
    'likesCount': 0,
    'viewsCount': 0,
    'updatedAt': '2026-01-01T00:00:00Z',
    'cover': <String, dynamic>{
      'id': 'cover-1',
      'url': 'https://example.com/1.jpg',
      'path': 'cover-1.jpg',
      'extern': <String, dynamic>{},
    },
    'metadata': <dynamic>[],
    'raw': <String, dynamic>{},
    'extern': <String, dynamic>{},
  };
}

void main() {
  test('插件条目缺少 source 时使用宿主传入的插件 id', () {
    final entries = mapToUnifiedComicSimplifyEntryInfoList(<dynamic>[
      _comicItem(),
    ], source: ' plugin-a ');

    expect(entries.single.source, 'plugin-a');
    expect(entries.single.from, 'plugin-a');
    expect('${entries.single.from}:${entries.single.id}', 'plugin-a:comic-1');
  });

  test('插件条目 source 为空串时回填宿主插件 id', () {
    final entries = mapToUnifiedComicSimplifyEntryInfoList(<dynamic>[
      _comicItem(source: ' '),
    ], source: 'plugin-a');

    expect(entries.single.from, 'plugin-a');
  });

  test('宿主传入 source 时覆盖插件条目的 source', () {
    final entries = mapToUnifiedComicSimplifyEntryInfoList(<dynamic>[
      _comicItem(source: 'wrong-plugin'),
    ], source: 'plugin-a');

    expect(entries.single.source, 'plugin-a');
    expect(entries.single.from, 'plugin-a');
  });

  test('未传宿主 source 时保留插件条目自带的 source', () {
    final entries = mapToUnifiedComicSimplifyEntryInfoList(<dynamic>[
      _comicItem(source: 'plugin-a'),
    ]);

    expect(entries.single.source, 'plugin-a');
    expect(entries.single.from, 'plugin-a');
  });
}
