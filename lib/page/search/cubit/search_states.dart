part of 'search_cubit.dart';

@freezed
abstract class SearchStates with _$SearchStates {
  const factory SearchStates({
    @Default('') String from,
    @Default("") String searchKeyword,
    @Default(<String, dynamic>{}) Map<String, dynamic> pluginExtern,
    @Default(<String, bool>{}) Map<String, bool> aggregateSources,
    // 书签跳转回放：只在跳转这一次请求里为 true，随 core.isSearchAggregate 发给插件；
    // 成功后 bloc 复位为 false，后续翻页走正常逻辑。json 持久化忽略。
    @Default(false) @JsonKey(includeToJson: false) bool isSearchAggregate,
    // 干净的搜索输入 extern：进入结果页/搜索页时记下，只含关键词与用户选择的
    // 筛选、排序参数，绝不包含插件响应回填的分页游标（nextUrl / prevUrl 等）。
    // 订阅快照与高级搜索弹窗都以它为基，避免 `blocState.pluginExtern = parsed.extern`
    // 把翻页游标写回输入。json 持久化忽略：需要时可由 [withSearchInputExtern] 现推。
    @Default(null)
    @JsonKey(includeToJson: false)
    Map<String, dynamic>? inputPluginExtern,
  }) = _SearchStates;

  factory SearchStates.initial() => const SearchStates();

  factory SearchStates.fromJson(Map<String, dynamic> json) =>
      _$SearchStatesFromJson(json);
}

/// 干净的搜索输入 extern。
///
/// 优先返回进入搜索时记下的初始参数；没有记录时退回当前 extern（兼容直接
/// 构造 [SearchStates] 的调用点）。返回值总是可变副本，调用方可安全修改。
Map<String, dynamic> searchInputExtern(SearchStates states) =>
    Map<String, dynamic>.from(states.inputPluginExtern ?? states.pluginExtern);

/// 补齐干净输入 extern：只在还没有记录时，用当前 extern 初始化一次。
///
/// 结果页首次成功搜索后 `pluginExtern` 会被响应回填成分页游标，因此必须在
/// 发出第一次请求之前调用；之后的复制都会原样带上已记录的值。
SearchStates withSearchInputExtern(SearchStates states) {
  if (states.inputPluginExtern != null) return states;
  return states.copyWith(
    inputPluginExtern: Map<String, dynamic>.from(states.pluginExtern),
  );
}
