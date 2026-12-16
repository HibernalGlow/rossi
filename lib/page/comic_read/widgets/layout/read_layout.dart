import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 阅读模式：条漫（竖向连续滚动，没有左右翻页方向可言）。
const int kReadModeColumn = 0;

/// 阅读模式：横翻单页，**下一页在右边**（`PageView` 不反转）。
///
/// 界面文案叫「右开」—— 向左翻是上一页。常量名按**阅读顺序**取（left-to-right），
/// 与「左开/右开」这两个字的方向词**不是同一个坐标系**，别拿名字反推行为。
const int kReadModeRowLtr = 1;

/// 阅读模式：横翻单页，**下一页在左边**（`PageView(reverse: true)`，漫画排版）。
///
/// 界面文案叫「左开」—— 点左半边就是下一页。见 [isReverseRowReadMode]。
const int kReadModeRowRtl = 2;

/// 阅读器通用动画时长。
const Duration kReaderAnimationDuration = Duration(milliseconds: 300);

/// 阅读器平滑滚动/翻页动画时长。
const Duration kReaderSmoothScrollDuration = Duration(milliseconds: 260);

/// 阅读器最小缩放比例。
const double kMinReaderScale = 1.0;

/// 阅读器最大缩放比例。
const double kMaxReaderScale = 4.0;

/// 双击缩放目标比例。
const double kDoubleTapZoomScale = 2.5;

/// 阅读器平移结束摩擦系数。
const double kReaderPanFriction = 0.00001;

/// 缩放锁定阈值：超过此比例认为处于放大状态，需要锁定滚动。
const double kScaleLockThreshold = 1.01;

/// 放大高清解码阈值：超过此比例才触发当前活跃页切换为原图分辨率，避免轻微误触触发重解码。
const double kZoomDecodeThreshold = 1.15;

bool isColumnReadMode(int readMode) => readMode == kReadModeColumn;

bool isReverseRowReadMode(int readMode) => readMode == kReadModeRowRtl;

/// 单/双页模式下的槽位总数闭式公式。
///
/// [splitCount] 为要拆成两半的图片条目数：拆分只是把「一个条目」变成「两个展示
/// 项」，配对仍在项上进行，所以先把项数算出来再套原来的公式。只在**行模式**传
/// （条漫里宽图本就该占满宽，不拆），且调用方必须与渲染侧用同一份判据 ——
/// 见 `test/comic_read/landscape_split_slot_agreement_test.dart` 那三方同源的钉子。
int getReadModeSlotCount({
  required int imageCount,
  required bool enableDoublePage,
  bool insertLeadingBlank = false,
  int splitCount = 0,
}) {
  if (imageCount <= 0) return 0;
  final itemCount = imageCount + (splitCount > 0 ? splitCount : 0);
  if (!enableDoublePage) return itemCount;
  if (insertLeadingBlank) return (itemCount + 2) ~/ 2;
  return (itemCount + 1) ~/ 2;
}

int getDisplayPageNumber({
  required int slotIndex,
  required bool enableDoublePage,
  bool insertLeadingBlank = false,
}) {
  final normalizedSlot = slotIndex < 0 ? 0 : slotIndex;
  if (!enableDoublePage) return normalizedSlot + 1;
  if (!insertLeadingBlank) return (normalizedSlot + 1) * 2 - 1;
  if (normalizedSlot <= 0) return 1;
  return normalizedSlot * 2;
}

int getStoredHistoryPageIndex({
  required int slotIndex,
  required bool enableDoublePage,
  bool insertLeadingBlank = false,
}) {
  return getDisplayPageNumber(
        slotIndex: slotIndex,
        enableDoublePage: enableDoublePage,
        insertLeadingBlank: insertLeadingBlank,
      ) +
      1;
}

/// 切换单页/双页后的粗定位槽位。
///
/// 双页切单页：当前双页槽位 ×2；单页切双页：当前单页槽位 ÷2 向下取整。
/// 不做章节边界和首页留白的精细换算。
int mapSlotForDoublePageToggle({
  required int currentSlot,
  required bool toDoublePage,
}) {
  final slot = currentSlot < 0 ? 0 : currentSlot;
  return toDoublePage ? slot ~/ 2 : slot * 2;
}

int getSlotIndexFromStoredHistoryPage({
  required int storedHistoryPage,
  required bool enableDoublePage,
  bool insertLeadingBlank = false,
}) {
  if (storedHistoryPage <= 1) return 0;
  final normalized = storedHistoryPage - 2;
  if (!enableDoublePage) {
    return normalized;
  }
  if (!insertLeadingBlank) {
    return normalized ~/ 2;
  }
  final displayPage = storedHistoryPage - 1;
  if (displayPage <= 1) return 0;
  return displayPage ~/ 2;
}

/// 跳页之后，画面是否真的落在目标槽位上。
///
/// `PageController.jumpToPage` 有几条**静默不落地**的路：控制器还没挂上、
/// 视口尺寸还是 0（那一下只记进 `_cachedPage`，读回来的 page 是 NaN）、
/// 位置越界被物理弹回。它不会告诉你发生了哪一种，只有跳完回读实际页才知道。
bool didLandOnSlot({required double? actualPage, required int targetSlot}) {
  return actualPage != null &&
      actualPage.isFinite &&
      (actualPage - targetSlot).abs() < 0.01;
}

/// 阅读器内容顶部偏移。
///
/// 在状态栏下方留出 5.0 的呼吸边距。
double getReaderTopOffset(BuildContext context) {
  return MediaQuery.paddingOf(context).top + 5.0;
}

/// 生成稳定的图片尺寸缓存索引。
///
/// 不同章节的同一 localPageIndex 会落到不同 bucket，避免缓存冲突。
int resolveStableSizeCacheIndex({
  required int chapterOrder,
  required int localPageIndex,
}) {
  return 100000 + (Object.hash(chapterOrder, localPageIndex) & 0x3FFFFFFF);
}

double getConstrainedImageWidth({
  required double containerWidth,
  required bool enableSidePadding,
  required int sidePaddingPercent,
}) {
  if (!enableSidePadding) {
    return containerWidth;
  }

  final clampedPercent = sidePaddingPercent.clamp(0, 30).toDouble();
  final widthFactor = (1 - (clampedPercent * 2 / 100)).clamp(0.4, 1.0);
  final targetWidth = containerWidth * widthFactor;
  return math.max(1, targetWidth);
}
