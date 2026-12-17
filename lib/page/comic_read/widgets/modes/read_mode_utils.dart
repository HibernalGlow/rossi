import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/model/page_split.dart';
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
///
/// [slice] 为这一格要显示原图的哪一半 —— 横长页被拆开时同一个 [entryIndex]
/// 会占两格，靠它区分；其余情况恒为 [PageSlice.full]。
class ReadModeSlotItem {
  const ReadModeSlotItem({
    required this.entryIndex,
    required this.entry,
    this.slice = PageSlice.full,
  });

  final int entryIndex;
  final ReadModeEntry entry;
  final PageSlice slice;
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

/// 把条目序列展开成「一格一条」的展示项：横长页拆成左右两格。
///
/// [isLandscape] 按**原始条目下标**回答这张图是不是横长页 —— 判定要读图片尺寸，
/// 由调用方提供，这里保持纯函数。只有图片条目会被拆：过渡卡片是一张卡片，
/// 拆成两半就变成两张半截卡片。[splitLandscapePages] 关掉时每条占一格，
/// [slice] 全是 [PageSlice.full]，与拆分之行为逐项一致。
List<ReadModeSlotItem> _expandReadModeSlotItems(
  List<ReadModeEntry> entries, {
  required bool splitLandscapePages,
  required SplitDirection direction,
  required bool Function(int entryIndex)? isLandscape,
}) {
  final items = <ReadModeSlotItem>[];
  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    final split =
        splitLandscapePages &&
        entry.type == ReadModeEntryType.image &&
        (isLandscape?.call(i) ?? false);
    if (split) {
      items.add(
        ReadModeSlotItem(entryIndex: i, entry: entry, slice: direction.first),
      );
      items.add(
        ReadModeSlotItem(entryIndex: i, entry: entry, slice: direction.second),
      );
    } else {
      items.add(ReadModeSlotItem(entryIndex: i, entry: entry));
    }
  }
  return items;
}

/// 单页模式的展示槽位：每格一张（半）图。
///
/// 横长页拆分后一格只画半页，翻页因此多出一格 —— 目录/进度条跳转要落回原图，
/// 得靠 [ReadModeSlotItem.entryIndex] 反查，不能把槽位下标当页码用。
List<ReadModeSlotItem> buildReadModeSinglePageSlots(
  List<ReadModeEntry> entries, {
  bool splitLandscapePages = false,
  SplitDirection direction = SplitDirection.leftFirst,
  bool Function(int entryIndex)? isLandscape,
}) {
  return _expandReadModeSlotItems(
    entries,
    splitLandscapePages: splitLandscapePages,
    direction: direction,
    isLandscape: isLandscape,
  );
}

/// 把 [entries] 按顺序合并为双页显示槽位。
///
/// 规则：
/// - 遇到过渡条目单独占一个槽位；
/// - 当 [soloWidePages] 为 true 且未开启 [splitLandscapePages] 时，满足
///   [isLandscape] 的宽页（见开き）独占一个槽位，并将连续普通图片切分为多个
///   独立配对段（runs），避免宽页被硬塞进半槽或打乱后续左右配对；
/// - 普通图片两两合并为一个槽位（左 + 可选右），若下一条是过渡或独占宽页则
///   右侧为空；
/// - [insertLeadingBlank] 为 true 时：
///   - 若某连续普通页段包含 [anchorEntryIndex]，段首是否留白由
///     `anchorOffset.isOdd != insertLeadingBlank` 决定，使「错开一页」始终作用于
///     读者当前所在段（而非卷中出现宽页后失效）；
///   - 否则若该段为全书首段或紧邻过渡卡片的新章节首段，段首插入「空白 | 首页」；
///   - 紧邻独占宽页之后且不含锚点的新段默认直接两两配对（宽页已重新对齐页序）。
///
/// 配对在 [buildReadModeSinglePageSlots] 那套展开结果上进行，所以开了横长页拆分后
/// 一个槽位可能是「上一张的右半 + 下一张的左半」。
List<ReadModeDoublePageSlot> buildReadModeDoublePageSlots(
  List<ReadModeEntry> entries, {
  bool insertLeadingBlank = false,
  bool splitLandscapePages = false,
  bool soloWidePages = false,
  int? anchorEntryIndex,
  SplitDirection direction = SplitDirection.leftFirst,
  bool Function(int entryIndex)? isLandscape,
}) {
  final items = _expandReadModeSlotItems(
    entries,
    splitLandscapePages: splitLandscapePages,
    direction: direction,
    isLandscape: isLandscape,
  );
  final effectiveSoloWide = soloWidePages && !splitLandscapePages;

  bool isSoloWideItem(ReadModeSlotItem item) =>
      effectiveSoloWide &&
      item.entry.type == ReadModeEntryType.image &&
      (isLandscape?.call(item.entryIndex) ?? false);

  final slots = <ReadModeDoublePageSlot>[];
  var cursor = 0;
  var isChapterStartRun = true;

  while (cursor < items.length) {
    final current = items[cursor];
    if (current.entry.type == ReadModeEntryType.transition) {
      slots.add(ReadModeDoublePageSlot.transition(current));
      cursor++;
      isChapterStartRun = true;
      continue;
    }

    if (isSoloWideItem(current)) {
      slots.add(ReadModeDoublePageSlot.images(left: current));
      cursor++;
      isChapterStartRun = false;
      continue;
    }

    final runStart = cursor;
    var runEnd = runStart;
    while (runEnd < items.length &&
        items[runEnd].entry.type == ReadModeEntryType.image &&
        !isSoloWideItem(items[runEnd])) {
      runEnd++;
    }

    int? anchorOffset;
    if (anchorEntryIndex != null) {
      for (var k = runStart; k < runEnd; k++) {
        if (items[k].entryIndex == anchorEntryIndex) {
          anchorOffset = k - runStart;
          break;
        }
      }
    }

    final bool leadBlank;
    if (anchorOffset != null) {
      leadBlank = anchorOffset.isOdd != insertLeadingBlank;
    } else if (isChapterStartRun) {
      leadBlank = insertLeadingBlank;
    } else {
      leadBlank = false;
    }

    var i = runStart;
    if (leadBlank && i < runEnd) {
      slots.add(ReadModeDoublePageSlot.images(right: items[i]));
      i++;
    }
    while (i < runEnd) {
      final left = items[i];
      i++;
      ReadModeSlotItem? right;
      if (i < runEnd) {
        right = items[i];
        i++;
      }
      slots.add(ReadModeDoublePageSlot.images(left: left, right: right));
    }

    cursor = runEnd;
    isChapterStartRun = false;
  }
  return slots;
}

/// 为双页中「当前槽位首图」计算锚点条目下标。
///
/// 若 [entryIndex] 越界、本身是过渡卡片或独占宽页，或所在连续普通页段长度不足 2
/// （无配对可言），返回 null。
int? resolveReadModeSpreadAnchorEntryIndex(
  List<ReadModeEntry> entries, {
  required int entryIndex,
  bool soloWidePages = false,
  bool splitLandscapePages = false,
  bool Function(int entryIndex)? isLandscape,
}) {
  if (entryIndex < 0 || entryIndex >= entries.length) return null;
  final target = entries[entryIndex];
  if (target.type != ReadModeEntryType.image) return null;

  final effectiveSoloWide = soloWidePages && !splitLandscapePages;
  bool isBreak(int index) {
    final entry = entries[index];
    if (entry.type != ReadModeEntryType.image) return true;
    return effectiveSoloWide && (isLandscape?.call(index) ?? false);
  }

  if (isBreak(entryIndex)) return null;

  var start = entryIndex;
  while (start > 0 && !isBreak(start - 1)) {
    start--;
  }
  var end = entryIndex + 1;
  while (end < entries.length && !isBreak(end)) {
    end++;
  }
  if (end - start < 2) return null;
  return entryIndex;
}

/// 把每个显示槽位装着的条目下标按显示顺序列出来。
///
/// 这是「槽位 ↔ 图片」的权威映射，两种配对共用同一份规则：
/// - 单页：每个条目独占一个槽位；
/// - 双页：与 [buildReadModeDoublePageSlots] 同源 —— 过渡卡片与独占宽页各自独占
///   一个槽位，普通图片两两合成一个槽位。
///
/// 双页槽位的**首条**就是渲染时排在前面（LTR 下即在左）的那一条，
/// 与 `ReaderSeamlessCubit._forEachDisplaySlot` 的 primary 约定一致。
///
/// [insertLeadingBlank] 与 [soloWidePages] 只在双页下有意义。
List<List<int>> buildReadModeSlotEntryIndexes(
  List<ReadModeEntry> entries, {
  required bool enableDoublePage,
  bool insertLeadingBlank = false,
  bool splitLandscapePages = false,
  bool soloWidePages = false,
  int? anchorEntryIndex,
  SplitDirection direction = SplitDirection.leftFirst,
  bool Function(int entryIndex)? isLandscape,
}) {
  if (entries.isEmpty) return const <List<int>>[];

  if (!enableDoublePage) {
    final items = buildReadModeSinglePageSlots(
      entries,
      splitLandscapePages: splitLandscapePages,
      direction: direction,
      isLandscape: isLandscape,
    );
    return List<List<int>>.generate(
      items.length,
      (index) => <int>[items[index].entryIndex],
      growable: false,
    );
  }

  final slots = buildReadModeDoublePageSlots(
    entries,
    insertLeadingBlank: insertLeadingBlank,
    splitLandscapePages: splitLandscapePages,
    soloWidePages: soloWidePages,
    anchorEntryIndex: anchorEntryIndex,
    direction: direction,
    isLandscape: isLandscape,
  );
  return List<List<int>>.generate(slots.length, (index) {
    final slot = slots[index];
    final transition = slot.transition;
    if (transition != null) return <int>[transition.entryIndex];
    return <int>[
      if (slot.left != null) slot.left!.entryIndex,
      if (slot.right != null) slot.right!.entryIndex,
    ];
  }, growable: false);
}

/// 配对方式变了以后，把 [slotIndex] 重新指向「同一张图」所在的槽位。
///
/// 切换单/双页（或首页留白 / 宽页独占 / 锚点偏移）时槽位下标换了含义：同样是第 10 个
/// 槽位，单页下是第 11 张图，双页下是第 21 张图。所以只能**以图为准**重算：
/// 先取当前槽位的首图当锚点（双页 → 单页时停在左页，单页 → 双页时停在原来那张），
/// 再到新配对里找装着这张图的槽位。
///
/// 纯函数，输入相同必然输出相同 —— 「切一下单双页，页数就跳回开头」那类回归
/// 全靠它钉住（见 `test/comic_read/read_mode_pairing_remap_test.dart`）。
int remapReadModeSlotIndexForPairingChange({
  required List<ReadModeEntry> entries,
  required int slotIndex,
  required bool wasDoublePage,
  required bool wasLeadingBlank,
  required bool useDoublePage,
  required bool useLeadingBlank,
  bool splitLandscapePages = false,
  bool wasSoloWidePages = false,
  bool useSoloWidePages = false,
  int? previousAnchorEntryIndex,
  int? nextAnchorEntryIndex,
  SplitDirection direction = SplitDirection.leftFirst,
  bool Function(int entryIndex)? isLandscape,
}) {
  final nextSlots = buildReadModeSlotEntryIndexes(
    entries,
    enableDoublePage: useDoublePage,
    insertLeadingBlank: useLeadingBlank,
    splitLandscapePages: splitLandscapePages,
    soloWidePages: useSoloWidePages,
    anchorEntryIndex: nextAnchorEntryIndex,
    direction: direction,
    isLandscape: isLandscape,
  );
  if (nextSlots.isEmpty) return 0;

  final previousSlots = buildReadModeSlotEntryIndexes(
    entries,
    enableDoublePage: wasDoublePage,
    insertLeadingBlank: wasLeadingBlank,
    splitLandscapePages: splitLandscapePages,
    soloWidePages: wasSoloWidePages,
    anchorEntryIndex: previousAnchorEntryIndex,
    direction: direction,
    isLandscape: isLandscape,
  );
  if (previousSlots.isEmpty) return slotIndex.clamp(0, nextSlots.length - 1);

  final previousSlot =
      previousSlots[slotIndex.clamp(0, previousSlots.length - 1)];
  if (previousSlot.isEmpty) return slotIndex.clamp(0, nextSlots.length - 1);

  final anchorEntryIndex = previousSlot.first;
  for (var i = 0; i < nextSlots.length; i++) {
    if (nextSlots[i].contains(anchorEntryIndex)) return i;
  }

  // 条目顺序在新旧配对里是同一份 ⇒ 新配对必然有槽位装得下锚点。真走到这里
  // 说明上面的分槽规则跟渲染侧漂移了，退化成「夹回合法范围」而不是抛异常。
  return slotIndex.clamp(0, nextSlots.length - 1);
}

/// 为 [entry] 构建一个居中的过渡卡片容器。
///
/// [containerWidth] 为外层容器宽度；[fixedCardSize] 非空时会把卡片约束为固定
/// 尺寸（列模式正方形），否则卡片在水平方向内边距中自适应。
Widget buildReadModeTransitionItem({
  required ReadModeEntry entry,
  required Color backgroundColor,
  required VoidCallback onTap,
  required double containerWidth,
  Size? fixedCardSize,
  EdgeInsets? outerPadding,
  EdgeInsets cardPadding = const EdgeInsets.symmetric(horizontal: 24),
  double minHeight = 320,
  double lineSpacing = 34,
}) {
  Widget card = ChapterTransitionCard(
    previousChapterOrder: entry.previousChapterOrder,
    previousChapterTitle: entry.previousChapterTitle,
    nextChapterOrder: entry.chapterOrder,
    nextChapterTitle: entry.chapterTitle,
    transitionStatus: entry.transitionStatus,
    backgroundColor: backgroundColor,
    minHeight: minHeight,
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
    padding: outerPadding,
    child: card,
  );
}
