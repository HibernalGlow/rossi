import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/util/text/chinese_convert.dart';

part 'search_subscription_state.freezed.dart';

enum SearchSubscriptionStatus { initial, loading, success, failure }

/// 订阅列表筛选：全部 / 有更新未读。
enum SearchSubscriptionFilter { all, unread }

/// 订阅列表排序。
enum SearchSubscriptionSort {
  /// 最近巡检时间倒序（默认）。
  recentCheck,

  /// 有更新的排前面，其次最近巡检时间倒序。
  recentUpdate,

  /// 订阅时间倒序。
  subscribed,
}

@freezed
abstract class SearchSubscriptionState with _$SearchSubscriptionState {
  const SearchSubscriptionState._();

  const factory SearchSubscriptionState({
    @Default(SearchSubscriptionStatus.initial) SearchSubscriptionStatus status,
    @Default(<SearchSubscription>[]) List<SearchSubscription> items,
    @Default(false) bool isCheckingUpdates,
    @Default('') String result,
    @Default(0) int revision,
    @Default(SearchSubscriptionFilter.all) SearchSubscriptionFilter filter,
    @Default(SearchSubscriptionSort.recentCheck) SearchSubscriptionSort sort,
  }) = _SearchSubscriptionState;

  /// 有更新的订阅条数（顶部红点口径）。
  int get updateCount =>
      items.where((item) => !item.deleted && hasUnreadUpdate(item)).length;

  bool hasUnreadUpdate(SearchSubscription subscription) =>
      !subscription.deleted && subscription.hasUpdate;

  /// 最近一次巡检时间；没有订阅时为 null。
  DateTime? get lastCheckTime {
    DateTime? latest;
    for (final item in items) {
      if (item.deleted) continue;
      if (latest == null || item.updateTime.isAfter(latest)) {
        latest = item.updateTime;
      }
    }
    return latest;
  }

  SearchSubscription? byKey(String uniqueKey) {
    for (final item in items) {
      if (item.uniqueKey == uniqueKey) return item;
    }
    return null;
  }

  /// 筛选 + 搜索 + 排序后的可见列表。
  ///
  /// 搜索匹配忽略大小写与繁简差异（与书架搜索同口径），
  /// 因此「關鍵詞」也能命中关键词、标题或插件名里的简体文本。
  List<SearchSubscription> visibleItems(String query) {
    final keyword = normalizeSearchText(query);
    final result = items
        .where(
          (item) =>
              !item.deleted &&
              (filter == SearchSubscriptionFilter.all ||
                  hasUnreadUpdate(item)) &&
              (keyword.isEmpty || _matchesQuery(item, keyword)),
        )
        .toList();
    result.sort(_compareItems);
    return result;
  }

  bool _matchesQuery(SearchSubscription item, String keyword) {
    bool hit(String value) => normalizeSearchText(value).contains(keyword);
    return hit(item.keyword) ||
        hit(item.detectedFirstComicTitle) ||
        hit(item.lastFirstComicTitle) ||
        hit(item.source);
  }

  int _compareItems(SearchSubscription left, SearchSubscription right) {
    if (sort == SearchSubscriptionSort.recentUpdate) {
      final leftUnread = hasUnreadUpdate(left);
      final rightUnread = hasUnreadUpdate(right);
      if (leftUnread != rightUnread) return rightUnread ? 1 : -1;
    }
    if (sort == SearchSubscriptionSort.subscribed) {
      final byCreated = right.createdAt.compareTo(left.createdAt);
      if (byCreated != 0) return byCreated;
    } else {
      final byCheck = right.updateTime.compareTo(left.updateTime);
      if (byCheck != 0) return byCheck;
    }
    return right.uniqueKey.compareTo(left.uniqueKey);
  }
}
