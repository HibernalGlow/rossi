import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';

/// 搜索订阅列表展示层纯函数：无 Flutter 依赖，方便单测。

/// 卡片封面：优先用最近检测到的第一本封面，否则退回占位。
UnifiedComicCover resolveSearchSubscriptionCover(
  SearchSubscription subscription,
) {
  final cover = subscription.cover;
  if (cover == null || cover.url.trim().isEmpty) {
    return const UnifiedComicCover(id: '', url: '', path: '', extern: {});
  }
  return UnifiedComicCover(
    id: cover.id.trim().isEmpty ? subscription.detectedFirstComicId : cover.id,
    url: cover.url,
    path: cover.path,
    extern: cover.extern,
  );
}

/// 卡片标题：关键词优先，空关键词时退回可读的筛选标签或图源。
///
/// 关键词可以为空（只按筛选条件订阅），此时把 extern 里的文本型取值拼出来，
/// 免得列表出现一排同样的「搜索订阅」。
String resolveSearchSubscriptionTitle(
  SearchSubscription subscription, {
  String pluginName = '',
  String emptyLabel = '',
}) {
  final keyword = subscription.keyword.trim();
  if (keyword.isNotEmpty) return keyword;

  final parts = <String>[];
  for (final entry in subscription.extern.entries) {
    final value = entry.value;
    if (value is String && value.trim().isNotEmpty) {
      parts.add(value.trim());
    } else if (value is List) {
      for (final item in value) {
        if (item is String && item.trim().isNotEmpty) {
          parts.add(item.trim());
        }
      }
    }
    if (parts.length >= 3) break;
  }
  if (parts.isNotEmpty) return parts.join(' · ');

  final name = pluginName.trim();
  if (name.isNotEmpty) return name;
  return subscription.source.trim().isEmpty
      ? emptyLabel
      : subscription.source.trim();
}

/// 未读口径：是否有红点。
bool hasSearchSubscriptionUpdate(SearchSubscription subscription) =>
    !subscription.deleted && subscription.hasUpdate;

/// 未读话数：检测到的第一本章节数 - 已确认基线，钳制到非负。
int searchSubscriptionUnreadChapters(SearchSubscription subscription) {
  if (!hasSearchSubscriptionUpdate(subscription)) return 0;
  final diff =
      subscription.detectedFirstChapterCount -
      subscription.lastFirstChapterCount;
  return diff > 0 ? diff : 0;
}

/// 短检测时间：当天只显示时分，同年省略年份（与追更列表口径一致）。
String formatSearchSubscriptionTime(DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final hm =
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
  final sameDay =
      local.year == current.year &&
      local.month == current.month &&
      local.day == current.day;
  if (sameDay) {
    return hm;
  }
  if (local.year == current.year) {
    return '${local.month}-${local.day} $hm';
  }
  return '${local.year}-${local.month}-${local.day} $hm';
}
