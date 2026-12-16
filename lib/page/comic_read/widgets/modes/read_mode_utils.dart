import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/model/seamless_transition_state.dart';
import 'package:zephyr/page/comic_read/widgets/transition/chapter_transition_card.dart';

/// 阅读模式条目类型：图片或章节过渡卡片。
enum ReadModeEntryType { image, transition }

/// 列/行阅读模式共用的条目数据模型。
class ReadModeEntry {
  const ReadModeEntry._({
    required this.type,
    required this.doc,
    required this.chapterId,
    required this.chapterOrder,
    required this.chapterTitle,
    required this.chapterPageIndex,
    required this.transitionStatus,
    this.previousChapterOrder,
    this.previousChapterTitle,
  });

  const ReadModeEntry.image({
    required Doc doc,
    required String chapterId,
    required int chapterOrder,
    required String chapterTitle,
    required int chapterPageIndex,
  }) : this._(
         type: ReadModeEntryType.image,
         doc: doc,
         chapterId: chapterId,
         chapterOrder: chapterOrder,
         chapterTitle: chapterTitle,
         chapterPageIndex: chapterPageIndex,
         transitionStatus: SeamlessTransitionStatus.ready,
       );

  const ReadModeEntry.transition({
    required int chapterOrder,
    required String chapterTitle,
    required int previousChapterOrder,
    required String previousChapterTitle,
    required SeamlessTransitionStatus transitionStatus,
  }) : this._(
         type: ReadModeEntryType.transition,
         doc: null,
         chapterId: null,
         chapterOrder: chapterOrder,
         chapterTitle: chapterTitle,
         chapterPageIndex: null,
         previousChapterOrder: previousChapterOrder,
         previousChapterTitle: previousChapterTitle,
         transitionStatus: transitionStatus,
       );

  final ReadModeEntryType type;
  final Doc? doc;
  final String? chapterId;
  final int chapterOrder;
  final String chapterTitle;
  final int? chapterPageIndex;
  final int? previousChapterOrder;
  final String? previousChapterTitle;
  final SeamlessTransitionStatus transitionStatus;
}

/// 双页槽位中的单个条目包装。
class ReadModeSlotItem {
  const ReadModeSlotItem({required this.entryIndex, required this.entry});

  final int entryIndex;
  final ReadModeEntry entry;
}

/// 列/行双页模式共用的显示槽位：过渡卡片或左右两张图片。
class ReadModeDoublePageSlot {
  const ReadModeDoublePageSlot._({
    required this.transition,
    required this.left,
    required this.right,
  });

  const ReadModeDoublePageSlot.transition(ReadModeSlotItem transition)
    : this._(transition: transition, left: null, right: null);

  const ReadModeDoublePageSlot.images({
    ReadModeSlotItem? left,
    ReadModeSlotItem? right,
  }) : this._(transition: null, left: left, right: right);

  final ReadModeSlotItem? transition;
  final ReadModeSlotItem? left;
  final ReadModeSlotItem? right;
}

/// 把 [entries] 按顺序合并为双页显示槽位。
///
/// 规则：
/// - 遇到过渡条目单独占一个槽位；
/// - 普通图片两两合并为一个槽位（左 + 可选右），若下一条是过渡则右侧为空；
/// - [insertLeadingBlank] 为 true 时，每个连续图片段开头先插入「空白 | 首页」。
List<ReadModeDoublePageSlot> buildReadModeDoublePageSlots(
  List<ReadModeEntry> entries, {
  bool insertLeadingBlank = false,
}) {
  final slots = <ReadModeDoublePageSlot>[];
  var i = 0;
  var needLeadingBlank = insertLeadingBlank;
  int? lastImageChapterOrder;
  while (i < entries.length) {
    final current = entries[i];
    if (current.type == ReadModeEntryType.transition) {
      slots.add(
        ReadModeDoublePageSlot.transition(
          ReadModeSlotItem(entryIndex: i, entry: current),
        ),
      );
      i++;
      needLeadingBlank = insertLeadingBlank;
      lastImageChapterOrder = null;
      continue;
    }

    if (lastImageChapterOrder != null &&
        current.chapterOrder != lastImageChapterOrder) {
      needLeadingBlank = insertLeadingBlank;
    }

    if (needLeadingBlank) {
      slots.add(
        ReadModeDoublePageSlot.images(
          right: ReadModeSlotItem(entryIndex: i, entry: current),
        ),
      );
      lastImageChapterOrder = current.chapterOrder;
      i++;
      needLeadingBlank = false;
      continue;
    }

    final left = ReadModeSlotItem(entryIndex: i, entry: current);
    i++;
    ReadModeSlotItem? right;
    if (i < entries.length &&
        entries[i].type == ReadModeEntryType.image &&
        entries[i].chapterOrder == current.chapterOrder) {
      right = ReadModeSlotItem(entryIndex: i, entry: entries[i]);
      i++;
    }
    lastImageChapterOrder = current.chapterOrder;
    slots.add(ReadModeDoublePageSlot.images(left: left, right: right));
  }
  return slots;
}

/// 为 [entry] 构建一个居中的过渡卡片容器。
///
/// [containerWidth] 为外层容器宽度；[contentWidth] 为受侧边留白约束后的阅读列宽。
Widget buildReadModeTransitionItem({
  required ReadModeEntry entry,
  required Color backgroundColor,
  required VoidCallback onTap,
  required double containerWidth,
  double? contentWidth,
  Size? fixedCardSize,
  EdgeInsets? outerPadding,
  EdgeInsets cardPadding = const EdgeInsets.symmetric(
    horizontal: 24,
    vertical: 22,
  ),
  double minHeight = 0,
  double lineSpacing = 14,
}) {
  final effectiveContentWidth = contentWidth ?? containerWidth;
  final hasSidePadding = effectiveContentWidth < containerWidth - 1;
  final resolvedMaxWidth = hasSidePadding
      ? math.min(effectiveContentWidth, 520.0)
      : math.min(math.max(containerWidth - 32.0, 200.0), 480.0);
  final resolvedOuterPadding = hasSidePadding
      ? EdgeInsets.symmetric(vertical: outerPadding?.vertical ?? 48) / 2
      : outerPadding;

  Widget card = ChapterTransitionCard(
    previousChapterOrder: entry.previousChapterOrder,
    previousChapterTitle: entry.previousChapterTitle,
    nextChapterOrder: entry.chapterOrder,
    nextChapterTitle: entry.chapterTitle,
    transitionStatus: entry.transitionStatus,
    backgroundColor: backgroundColor,
    minHeight: minHeight,
    maxWidth: resolvedMaxWidth,
    padding: cardPadding,
    lineSpacing: lineSpacing,
    onTap: onTap,
  );

  if (fixedCardSize != null) {
    card = SizedBox(
      width: fixedCardSize.width,
      height: fixedCardSize.height,
      child: card,
    );
  }

  return Container(
    color: backgroundColor,
    width: containerWidth,
    alignment: Alignment.center,
    padding: resolvedOuterPadding,
    child: card,
  );
}
