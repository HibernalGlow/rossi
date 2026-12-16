import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';

/// 一次巡检的结论：落库用的新记录 + 是否属于「本轮新出现的更新」。
class SearchSubscriptionCheckResult {
  const SearchSubscriptionCheckResult({
    required this.subscription,
    required this.newlyUpdated,
  });

  final SearchSubscription subscription;

  /// `hasUpdate` 由 false 变 true 才算新更新：已经在红点里的条目不会重复计数，
  /// 避免每次刷新都弹一轮通知。
  final bool newlyUpdated;
}

/// 纯的「列表封面」转换：插件列表项 → 可持久化的 [ComicImage]。
ComicImage searchSubscriptionCoverOf(UnifiedComicListItem comic) => ComicImage(
  id: comic.id,
  url: comic.cover.url,
  name: '',
  path: comic.cover.cachePath,
  extern: comic.cover.extern,
);

/// 单条订阅的巡检判定：不碰数据库、不发请求，供单测直接覆盖。
///
/// [firstComic] 是**第 1 页经过屏蔽词过滤后**的第一本；为 null 表示搜索失败
/// 或过滤后为空。[firstChapterCount] 是该漫画的在线章节数，为 null 表示详情
/// 拉取失败。
///
/// 判定口径（基线永远是 `last*`，即用户已经看到过的状态）：
/// - 拉不到第一本：`lastCheckFailed = true`，`last*` / `detected*` / `hasUpdate`
///   全部原样保留——网络抖动不能把红点清掉。
/// - 第一本换了人（id 或标题变化）：直接 `hasUpdate = true`，章节数取详情结果，
///   详情失败按 0 记，保证「最新一本更新」不会丢。
/// - 第一本没换：详情失败按失败处理；章节数变大才 `hasUpdate = true`，
///   `<=` 基线时才算「确实没更新」并清掉红点。
SearchSubscriptionCheckResult resolveSearchSubscriptionCheck({
  required SearchSubscription subscription,
  required UnifiedComicListItem? firstComic,
  required int? firstChapterCount,
  required DateTime now,
}) {
  final wasUpdate = subscription.hasUpdate;

  if (firstComic == null) {
    return SearchSubscriptionCheckResult(
      subscription: subscription.copyWith(
        lastCheckFailed: true,
        updateTime: now,
        updatedAt: now,
      ),
      newlyUpdated: false,
    );
  }

  final firstId = firstComic.id.trim();
  final firstTitle = firstComic.title;
  final firstChanged =
      firstId != subscription.lastFirstComicId ||
      firstTitle != subscription.lastFirstComicTitle;

  if (firstChanged) {
    // 章节数拿不到就按 0：宁可让未读话数显示 0，也不能因为详情失败把
    // 「第一本换成新漫画」这个更新吞掉。
    final chapterCount = firstChapterCount ?? 0;
    return SearchSubscriptionCheckResult(
      subscription: subscription.copyWith(
        detectedFirstComicId: firstId,
        detectedFirstComicTitle: firstTitle,
        detectedFirstChapterCount: chapterCount,
        cover: searchSubscriptionCoverOf(firstComic),
        hasUpdate: true,
        lastCheckFailed: false,
        updateTime: now,
        updatedAt: now,
      ),
      newlyUpdated: !wasUpdate,
    );
  }

  if (firstChapterCount == null) {
    return SearchSubscriptionCheckResult(
      subscription: subscription.copyWith(
        lastCheckFailed: true,
        updateTime: now,
        updatedAt: now,
      ),
      newlyUpdated: false,
    );
  }

  final hasNewChapters = firstChapterCount > subscription.lastFirstChapterCount;
  return SearchSubscriptionCheckResult(
    subscription: subscription.copyWith(
      detectedFirstComicId: firstId,
      detectedFirstComicTitle: firstTitle,
      detectedFirstChapterCount: firstChapterCount,
      cover: searchSubscriptionCoverOf(firstComic),
      hasUpdate: hasNewChapters,
      lastCheckFailed: false,
      updateTime: now,
      updatedAt: now,
    ),
    newlyUpdated: hasNewChapters && !wasUpdate,
  );
}

/// 进结果页即确认：把「第一页第一本」记为已确认基线并清掉红点。
///
/// [firstChapterCount] 为 null 时依次退回：检测到的章节数（同一本且已知）→
/// 原基线章节数。id 与标题不变且本来就没有红点时返回 null，调用方无需落库。
SearchSubscription? resolveSearchSubscriptionSyncFromPage({
  required SearchSubscription? subscription,
  required UnifiedComicListItem? firstComic,
  required int? firstChapterCount,
  required DateTime now,
}) {
  if (subscription == null || subscription.deleted || firstComic == null) {
    return null;
  }

  final firstId = firstComic.id.trim();
  final firstTitle = firstComic.title;
  final sameFirst =
      firstId == subscription.lastFirstComicId &&
      firstTitle == subscription.lastFirstComicTitle;

  int resolvedCount;
  // 是否真的解析出了当前第一本的章节数（决定了要不要同步对齐 detected*）。
  bool countResolved;
  if (firstChapterCount != null && firstChapterCount > 0) {
    resolvedCount = firstChapterCount;
    countResolved = true;
  } else if (firstId == subscription.detectedFirstComicId &&
      subscription.detectedFirstChapterCount > 0) {
    resolvedCount = subscription.detectedFirstChapterCount;
    countResolved = true;
  } else {
    resolvedCount = subscription.lastFirstChapterCount;
    countResolved = false;
  }

  final unchanged =
      sameFirst &&
      resolvedCount == subscription.lastFirstChapterCount &&
      !subscription.hasUpdate &&
      !subscription.lastCheckFailed;
  if (unchanged) return null;

  return subscription.copyWith(
    lastFirstComicId: firstId,
    lastFirstComicTitle: firstTitle,
    lastFirstChapterCount: resolvedCount,
    // 章节数没解析出来时不乱写 detected：等后台详情补齐后再对齐，
    // 免得把「检测到更新的第一本」这条线索抹掉。
    detectedFirstComicId: countResolved ? firstId : null,
    detectedFirstComicTitle: countResolved ? firstTitle : null,
    detectedFirstChapterCount: countResolved ? resolvedCount : null,
    cover: searchSubscriptionCoverOf(firstComic),
    hasUpdate: false,
    lastCheckFailed: false,
    updatedAt: now,
  );
}

/// 「标为已读」：把 `last*` 对齐到 `detected*` 并清掉红点。
///
/// 没有红点、基线也已对齐、且没有失败标记时返回 null（无需落库）。
SearchSubscription? resolveSearchSubscriptionRead(
  SearchSubscription subscription,
  DateTime now,
) {
  if (subscription.deleted) return null;

  final hasDetected = subscription.detectedFirstComicId.trim().isNotEmpty;
  final alignedId = hasDetected
      ? subscription.detectedFirstComicId
      : subscription.lastFirstComicId;
  final alignedTitle = hasDetected
      ? subscription.detectedFirstComicTitle
      : subscription.lastFirstComicTitle;
  final alignedCount = hasDetected
      ? (subscription.detectedFirstChapterCount >
                subscription.lastFirstChapterCount
            ? subscription.detectedFirstChapterCount
            : subscription.lastFirstChapterCount)
      : subscription.lastFirstChapterCount;

  final unchanged =
      !subscription.hasUpdate &&
      !subscription.lastCheckFailed &&
      alignedId == subscription.lastFirstComicId &&
      alignedTitle == subscription.lastFirstComicTitle &&
      alignedCount == subscription.lastFirstChapterCount;
  if (unchanged) return null;

  return subscription.copyWith(
    lastFirstComicId: alignedId,
    lastFirstComicTitle: alignedTitle,
    lastFirstChapterCount: alignedCount,
    hasUpdate: false,
    lastCheckFailed: false,
    updatedAt: now,
  );
}
