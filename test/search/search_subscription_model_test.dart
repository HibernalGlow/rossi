import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';

const _cover = ComicImage(
  id: 'c1',
  url: 'https://e/1.jpg',
  name: '1.jpg',
  path: '1.jpg',
  extern: {'path': '1.jpg'},
);

SearchSubscription _subscription({
  String uniqueKey = 'sub:bika:abc',
  Map<String, dynamic> extern = const {'sort': 'new'},
  bool hasUpdate = true,
  DateTime? updatedAt,
}) {
  final now = updatedAt ?? DateTime.utc(2026, 1, 2, 3, 4, 5);
  return SearchSubscription(
    uniqueKey: uniqueKey,
    source: 'bika',
    keyword: 'kw',
    extern: extern,
    lastFirstComicId: 'c1',
    lastFirstComicTitle: 'First',
    lastFirstChapterCount: 3,
    detectedFirstComicId: 'c2',
    detectedFirstComicTitle: 'Second',
    detectedFirstChapterCount: 5,
    cover: _cover,
    hasUpdate: hasUpdate,
    updateTime: now,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('SearchSubscription JSON', () {
    test('toJson / fromJson 往返保留全部持久化字段', () {
      final model = _subscription();
      final json = model.toJson();

      // extern 落成 `externJson` 字符串列（与 SearchBookmark 一致）。
      expect(json['externJson'], isA<String>());
      expect(json['cover'], isA<String>());

      final restored = SearchSubscription.fromJson(json);
      expect(restored.uniqueKey, model.uniqueKey);
      expect(restored.source, model.source);
      expect(restored.keyword, model.keyword);
      expect(restored.extern, model.extern);
      expect(restored.lastFirstComicId, 'c1');
      expect(restored.lastFirstChapterCount, 3);
      expect(restored.detectedFirstComicTitle, 'Second');
      expect(restored.detectedFirstChapterCount, 5);
      expect(restored.cover, _cover);
      expect(restored.hasUpdate, isTrue);
      expect(restored.updateTime, model.updateTime);
      expect(restored.deleted, isFalse);
      expect(restored.schemaVersion, 1);
    });

    test('lastCheckFailed 只是运行期标记，不进 JSON', () {
      final model = _subscription().copyWith(lastCheckFailed: true);
      expect(model.lastCheckFailed, isTrue);
      expect(model.toJson().containsKey('lastCheckFailed'), isFalse);

      final restored = SearchSubscription.fromJson(model.toJson());
      expect(restored.lastCheckFailed, isFalse);
    });

    test('缺字段 / null 值回退到安全默认值', () {
      final restored = SearchSubscription.fromJson(<String, dynamic>{
        'uniqueKey': 'sub:bika:abc',
        'source': 'bika',
        'keyword': 'kw',
        'externJson': null,
        'cover': null,
        'hasUpdate': null,
        'updateTime': null,
      });

      expect(restored.id, 0);
      expect(restored.extern, isEmpty);
      expect(restored.cover, isNull);
      expect(restored.lastFirstComicId, '');
      expect(restored.lastFirstComicTitle, '');
      expect(restored.lastFirstChapterCount, 0);
      expect(restored.detectedFirstComicId, '');
      expect(restored.detectedFirstChapterCount, 0);
      expect(restored.hasUpdate, isFalse);
      expect(restored.deleted, isFalse);
      expect(restored.schemaVersion, 1);
      expect(restored.updateTime, DateTime.utc(1970));
      expect(restored.createdAt, DateTime.utc(1970));
      expect(restored.updatedAt, DateTime.utc(1970));
    });

    test('服务端返回对象形态的 externJson 也能解析', () {
      final restored = SearchSubscription.fromJson(<String, dynamic>{
        'uniqueKey': 'sub:bika:abc',
        'source': 'bika',
        'keyword': 'kw',
        'externJson': <String, dynamic>{
          'sort': 'new',
          'filters': <String, dynamic>{'tag': 'x'},
        },
      });
      expect(restored.extern['sort'], 'new');
      expect(restored.extern['filters'], {'tag': 'x'});
    });

    test('copyWith 只覆盖传入字段', () {
      final model = _subscription();
      final updated = model.copyWith(
        hasUpdate: false,
        detectedFirstChapterCount: 9,
      );
      expect(updated.hasUpdate, isFalse);
      expect(updated.detectedFirstChapterCount, 9);
      expect(updated.extern, model.extern);
      expect(updated.cover, model.cover);
      expect(updated.updatedAt, model.updatedAt);
    });
  });

  group('searchSubscriptionUniqueKey', () {
    test('同一图源 + 关键词 + 参数得到同一个键（trim 生效）', () {
      expect(
        searchSubscriptionUniqueKey('bika', 'kw', const {'sort': 'new'}),
        searchSubscriptionUniqueKey(' bika ', ' kw ', const {'sort': 'new'}),
      );
    });

    test('extern 的键顺序不影响结果（递归排序）', () {
      final first = searchSubscriptionUniqueKey('bika', 'kw', {
        'sort': 'new',
        'filters': {'tag': 'x', 'year': 2024},
        'page': 1,
      });
      final second = searchSubscriptionUniqueKey('bika', 'kw', {
        'page': 1,
        'filters': {'year': 2024, 'tag': 'x'},
        'sort': 'new',
      });
      expect(first, second);
    });

    test('数组保持原顺序：顺序不同就是不同订阅', () {
      expect(
        searchSubscriptionUniqueKey('bika', 'kw', {
          'tags': ['a', 'b'],
        }),
        isNot(
          searchSubscriptionUniqueKey('bika', 'kw', {
            'tags': ['b', 'a'],
          }),
        ),
      );
    });

    test('图源 / 关键词 / 参数任一不同都会换键', () {
      final base = searchSubscriptionUniqueKey('bika', 'kw', const {'p': 1});
      expect(
        base,
        isNot(searchSubscriptionUniqueKey('jm', 'kw', const {'p': 1})),
      );
      expect(
        base,
        isNot(searchSubscriptionUniqueKey('bika', 'kw2', const {'p': 1})),
      );
      expect(
        base,
        isNot(searchSubscriptionUniqueKey('bika', 'kw', const {'p': 2})),
      );
      expect(base, isNot(searchSubscriptionUniqueKey('bika', 'kw', const {})));
    });

    test('键形如 sub:<source>:<hash>，空 extern 也稳定', () {
      final empty = searchSubscriptionUniqueKey('bika', 'kw', const {});
      expect(empty, startsWith('sub:bika:'));
      expect(empty.length, greaterThan('sub:bika:'.length));
      expect(empty, searchSubscriptionUniqueKey('bika', 'kw', const {}));
    });
  });
}
