import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/network/http/plugin/unified_comic_plugin.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart';
import 'package:zephyr/page/search_result/models/bloc_state.dart';
import 'package:zephyr/page/search_result/models/comic_number.dart';
import 'package:zephyr/page/search_result/models/unified_plugin_search.dart';

Future<BlocState> getPluginSearchResult(
  SearchEvent event,
  BlocState blocState,
) async {
  final pluginId = event.searchStates.from.trim();
  if (pluginId.isEmpty) {
    throw StateError('search source is empty');
  }
  final extern = Map<String, dynamic>.from(event.searchStates.pluginExtern);
  final response = await callUnifiedComicPlugin(
    pluginId: pluginId,
    fnPath: 'searchComic',
    // 标志只走 payload 顶层（core），不进 extern，避免响应 echo 回来污染翻页。
    core: {
      'keyword': event.searchStates.searchKeyword,
      'page': event.page,
      'isSearchAggregate': event.searchStates.isSearchAggregate,
    },
    extern: extern,
  );
  final parsed = UnifiedPluginSearchResponse.fromMap(
    response.data,
    source: response.source,
    fallbackPage: event.page,
  );

  return applyPluginSearchResponse(event, blocState, parsed);
}

BlocState applyPluginSearchResponse(
  SearchEvent event,
  BlocState blocState,
  UnifiedPluginSearchResponse parsed,
) {
  final list = parsed.items
      .map((item) => _toUnifiedComic(item, event.page, parsed.source))
      .toList();

  final seenKeys = <String>{
    for (final existing in blocState.comics) ?_searchComicDedupeKey(existing),
  };
  final uniqueList = <ComicNumber>[];
  for (final item in list) {
    final key = _searchComicDedupeKey(item);
    if (key != null && !seenKeys.add(key)) {
      continue;
    }
    uniqueList.add(item);
  }

  final resolvedPage = parsed.paging.page > 0 ? parsed.paging.page : event.page;
  blocState.pagesCount =
      event.status == SearchStatus.loadingMore && resolvedPage < event.page
      ? event.page
      : resolvedPage;
  blocState.hasReachedMax =
      parsed.paging.hasReachedMax ||
      list.isEmpty ||
      (event.status == SearchStatus.loadingMore && uniqueList.isEmpty);
  blocState.comics = [...blocState.comics, ...uniqueList];
  blocState.pluginExtern = parsed.extern;
  return blocState;
}

String? _searchComicDedupeKey(ComicNumber item) {
  final id = item.comic.id.trim();
  if (id.isEmpty) return null;
  return '${item.comic.source.trim()}:$id';
}

ComicNumber _toUnifiedComic(
  UnifiedPluginSearchItem item,
  int page,
  String source,
) {
  return ComicNumber(
    buildNumber: page,
    comic: unifiedComicFromPluginSearchItem(item, source),
  );
}
