import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart';
import 'package:zephyr/page/search_result/method/get_plugin_result.dart';
import 'package:zephyr/page/search_result/models/bloc_state.dart';
import 'package:zephyr/page/search_result/models/unified_plugin_search.dart';

UnifiedPluginSearchResponse _searchResponse({
  required List<String> ids,
  int? page,
  bool hasReachedMax = false,
  int fallbackPage = 1,
}) {
  return UnifiedPluginSearchResponse.fromMap(
    {
      'source': 'test-plugin',
      'extern': {'nextUrl': 'https://example.com/page/${(page ?? fallbackPage) + 1}'},
      'data': {
        'paging': {
          'page': ?page,
          'pages': 10,
          'total': 100,
          'hasReachedMax': hasReachedMax,
        },
        'items': [
          for (final id in ids)
            {
              'source': 'test-plugin',
              'id': id,
              'title': 'Comic $id',
              'cover': {'id': id, 'url': '', 'path': '', 'extern': {}},
              'metadata': [],
            },
        ],
      },
    },
    source: 'test-plugin',
    fallbackPage: fallbackPage,
  );
}

void main() {
  test('搜索翻页跨页去重，重复 book 不会再次追加', () {
    final blocState = BlocState();
    final page1Event = const SearchEvent(
      status: SearchStatus.initial,
      page: 1,
      searchStates: SearchStates(from: 'test-plugin', searchKeyword: 'tag'),
    );
    applyPluginSearchResponse(
      page1Event,
      blocState,
      _searchResponse(ids: ['1', '2', '3'], page: 1),
    );
    expect(blocState.comics.map((e) => e.comic.id).toList(), ['1', '2', '3']);
    expect(blocState.hasReachedMax, isFalse);

    final page2Event = page1Event.copyWith(
      status: SearchStatus.loadingMore,
      page: 2,
    );
    applyPluginSearchResponse(
      page2Event,
      blocState,
      _searchResponse(ids: ['2', '3', '4', '5'], page: 2),
    );
    expect(blocState.comics.map((e) => e.comic.id).toList(), [
      '1',
      '2',
      '3',
      '4',
      '5',
    ]);
    expect(blocState.pagesCount, 2);
    expect(blocState.hasReachedMax, isFalse);
  });

  test('插件缺省或回退 paging.page 时不会把当前页重置回第 1 页', () {
    final blocState = BlocState();
    final page1Event = const SearchEvent(
      status: SearchStatus.initial,
      page: 1,
      searchStates: SearchStates(from: 'test-plugin', searchKeyword: 'tag'),
    );
    applyPluginSearchResponse(
      page1Event,
      blocState,
      _searchResponse(ids: ['1', '2'], page: 1),
    );

    final page2Event = page1Event.copyWith(
      status: SearchStatus.loadingMore,
      page: 2,
    );
    applyPluginSearchResponse(
      page2Event,
      blocState,
      _searchResponse(ids: ['3', '4'], page: null, fallbackPage: 2),
    );
    expect(blocState.pagesCount, 2);

    final page3Event = page1Event.copyWith(
      status: SearchStatus.loadingMore,
      page: 3,
    );
    applyPluginSearchResponse(
      page3Event,
      blocState,
      _searchResponse(ids: ['5', '6'], page: 1, fallbackPage: 3),
    );
    expect(blocState.pagesCount, 3);
  });

  test('翻页返回整页已出现过的 book 时自动标记 hasReachedMax', () {
    final blocState = BlocState();
    final page1Event = const SearchEvent(
      status: SearchStatus.initial,
      page: 1,
      searchStates: SearchStates(from: 'test-plugin', searchKeyword: 'tag'),
    );
    applyPluginSearchResponse(
      page1Event,
      blocState,
      _searchResponse(ids: ['1', '2', '3'], page: 1),
    );

    final page2Event = page1Event.copyWith(
      status: SearchStatus.loadingMore,
      page: 2,
    );
    applyPluginSearchResponse(
      page2Event,
      blocState,
      _searchResponse(ids: ['1', '2', '3'], page: 2),
    );
    expect(blocState.comics.map((e) => e.comic.id).toList(), ['1', '2', '3']);
    expect(blocState.hasReachedMax, isTrue);
  });
}
