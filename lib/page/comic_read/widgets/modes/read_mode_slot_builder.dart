import 'package:zephyr/reader/auto_trim_settings.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/model/reader_frame.dart';
import 'package:zephyr/page/comic_read/model/reader_presentation.dart';
import 'package:zephyr/page/comic_read/model/page_split.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_image_builder.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_transition_style.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';

/// 阅读模式渲染轴。
enum ReadModeAxis { column, row }

/// 把单个显示槽位渲染为 Widget，不关心外层滚动容器。
///
/// [singleItem] 与 [doublePageSlot] 有且仅有一个非 null：
/// - 单页模式使用 [singleItem]；
/// - 双页模式使用 [doublePageSlot]。
///
/// [viewportHeight] 是这一帧能占到的**高度**（横翻 = 一整页的高；条漫 = 视口高，
/// 只有 `fit-height` 会用到它）。呈现层没有参与（算不出帧）时整条链路退回
/// 改造前的铺排，第一帧因此与今天一致。
Widget buildReadModeSlot({
  required BuildContext context,
  required int slotIndex,
  required ReadModeSlotItem? singleItem,
  required ReadModeDoublePageSlot? doublePageSlot,
  required ReadModeAxis axis,
  required double containerWidth,
  required double contentWidth,
  required double viewportHeight,
  required ReaderPresentation presentation,
  required Color backgroundColor,
  required bool isRtl,
  required String comicId,
  required String from,
  required ValueChanged<int>? onTransitionAction,
  required ReadModeTransitionStyle transitionStyle,
  bool seamlessDoublePage = false,
}) {
  assert(
    (singleItem == null) != (doublePageSlot == null),
    '必须且只能传入 singleItem 或 doublePageSlot 之一',
  );

  // 图片槽位不能再铺一层静态底色，否则会把阅读器底下的自适应背景完全遮住。
  // 章节过渡卡片仍保留自己的静态底色。
  final imageBackgroundColor =
      context.readEffectiveReadSetting().readerAmbientEnabled
      ? Colors.transparent
      : backgroundColor;

  if (singleItem != null) {
    final entry = singleItem.entry;
    if (entry.type == ReadModeEntryType.transition) {
      return buildReadModeTransitionItem(
        entry: entry,
        backgroundColor: backgroundColor,
        onTap: () => onTransitionAction?.call(entry.chapterOrder),
        containerWidth: containerWidth,
        fixedCardSize: transitionStyle.fixedCardSize,
        outerPadding: transitionStyle.outerPadding,
        cardPadding: transitionStyle.cardPadding,
        minHeight: transitionStyle.minHeight,
        lineSpacing: transitionStyle.lineSpacing,
      );
    }

    if (axis == ReadModeAxis.column) {
      return _buildColumnSingleImage(
        context: context,
        slotIndex: slotIndex,
        item: singleItem,
        containerWidth: containerWidth,
        contentWidth: contentWidth,
        viewportHeight: viewportHeight,
        presentation: presentation,
        backgroundColor: imageBackgroundColor,
        comicId: comicId,
        from: from,
      );
    }

    return _buildRowFrame(
      context: context,
      slotIndex: slotIndex,
      items: [singleItem],
      containerWidth: containerWidth,
      contentWidth: contentWidth,
      viewportHeight: viewportHeight,
      presentation: presentation,
      backgroundColor: imageBackgroundColor,
      isRtl: isRtl,
      comicId: comicId,
      from: from,
      // 条漫以外的一帧只有一张图时，「双页留缝」没有可言。
      seamless: true,
    );
  }

  final slot = doublePageSlot!;
  if (slot.transition != null) {
    final entry = slot.transition!.entry;
    return buildReadModeTransitionItem(
      entry: entry,
      backgroundColor: backgroundColor,
      onTap: () => onTransitionAction?.call(entry.chapterOrder),
      containerWidth: containerWidth,
      fixedCardSize: transitionStyle.fixedCardSize,
      outerPadding: transitionStyle.outerPadding,
      cardPadding: transitionStyle.cardPadding,
      minHeight: transitionStyle.minHeight,
      lineSpacing: transitionStyle.lineSpacing,
    );
  }

  if (axis == ReadModeAxis.column) {
    return _buildColumnDoublePageImage(
      context: context,
      slot: slot,
      slotIndex: slotIndex,
      containerWidth: containerWidth,
      contentWidth: contentWidth,
      backgroundColor: imageBackgroundColor,
      isRtl: isRtl,
      comicId: comicId,
      from: from,
    );
  }

  final items = <ReadModeSlotItem>[
    if (slot.left != null) slot.left!,
    if (slot.right != null) slot.right!,
  ];
  if (items.isEmpty) return const SizedBox.shrink();

  return _buildRowFrame(
    context: context,
    slotIndex: slotIndex,
    items: items,
    containerWidth: containerWidth,
    contentWidth: contentWidth,
    viewportHeight: viewportHeight,
    presentation: presentation,
    backgroundColor: imageBackgroundColor,
    isRtl: isRtl,
    comicId: comicId,
    from: from,
    seamless: seamlessDoublePage,
  );
}

// ── 横翻：呈现层真正生效的那条路 ────────────────────────────────────────────

/// 横翻一帧（1 或 2 页）的排布。
///
/// 先按**帧**算（整帧铺进视口，与 neoview 同一口径），再决定怎么**摆**：
/// - [seamless] 开 → 两张图紧挨着（帧本来就是紧挨着算的，直接排）；
/// - [seamless] 关 → 各自居中在自己的半宽格里，窄图旁留出缝（改造前的观感）。
Widget _buildRowFrame({
  required BuildContext context,
  required int slotIndex,
  required List<ReadModeSlotItem> items,
  required double containerWidth,
  required double contentWidth,
  required double viewportHeight,
  required ReaderPresentation presentation,
  required Color backgroundColor,
  required bool isRtl,
  required String comicId,
  required String from,
  required bool seamless,
}) {
  final cacheIndices = items
      .map((item) => _resolveImageCacheIndex(item.entry, item.entryIndex))
      .toList();

  return BlocSelector<
    ImageSizeCubit,
    ImageSizeState,
    List<({Size cached, Size? intrinsic, bool resolved})>
  >(
    selector: (state) => [
      for (final pair in items.indexed)
        () {
          final sliced = _sliceSizes(
            pair.$2.slice,
            cached: state.getSizeValue(cacheIndices[pair.$1]),
            intrinsic: state.getIntrinsic(cacheIndices[pair.$1]),
          );
          return (
            cached: sliced.cached,
            intrinsic: sliced.intrinsic,
            resolved: state.resolvedIndices.contains(cacheIndices[pair.$1]),
          );
        }(),
    ],
    builder: (context, sizes) {
      // 未知真实尺寸时（本地 GPU 尚未上报 intrinsic，或在线/外部页既无 intrinsic
      // 也无已测量的尺寸缓存）不能把 1:1.2 的默认占位比例当真。
      // 先让图片在视口内按原比例等比显示，真实尺寸上报后再交给帧模型。
      final awaitingSize = items.indexed.any((item) {
        final size = sizes[item.$1];
        if (item.$2.entry.doc?.extern['isLocalGpu'] == true) {
          return size.intrinsic == null;
        }
        return size.intrinsic == null && !size.resolved;
      });
      var frame = awaitingSize
          ? null
          : _frameOf(
              sizes: [
                for (final size in sizes)
                  (cached: size.cached, intrinsic: size.intrinsic),
              ],
              contentWidth: contentWidth,
              viewportHeight: viewportHeight,
              presentation: presentation,
            );
      // 本地页在解码后才知道尺寸。始终使用同一棵 Positioned → 图片子树，
      // 否则切出旧 Row 时会销毁刚预取好的位图、原生预取状态和动图探测结果。
      if (awaitingSize &&
          items.every((item) => item.entry.doc?.extern['isLocalGpu'] == true)) {
        final panel = Size(contentWidth / items.length, viewportHeight);
        frame = ReaderFrame(
          pages: List.filled(
            items.length,
            ReaderPlacedPage(boxSize: panel, paintSize: panel, rotation: 0),
          ),
          size: Size(contentWidth, viewportHeight),
        );
      }
      // 帧里少了一页就意味着「这一帧里谁占哪儿」和条目顺序对不上了 —— 与其错配，
      // 整帧退回按视口铺排。
      if (frame == null || frame.pages.length != items.length) {
        return _legacyRowSlot(
          context: context,
          slotIndex: slotIndex,
          items: items,
          cacheIndices: cacheIndices,
          containerWidth: containerWidth,
          contentWidth: contentWidth,
          backgroundColor: backgroundColor,
          isRtl: isRtl,
          comicId: comicId,
          from: from,
          seamless: seamless,
        );
      }

      // RTL（左开）下两张图左右互换，与改造前同一处理。
      var order = [for (var i = 0; i < items.length; i++) i];
      if (isRtl) order = order.reversed.toList();

      // 每页摆在哪**全部自己算死** —— 帧模型已经把尺寸算出来了，摆放就不该再交给
      // 会自己做主的布局原语。这里踩过两个坑，都记在这儿免得回改：
      // - `UnconstrainedBox` 带 `DebugOverflowIndicatorMixin`：子节点比容器高就画
      //   黄黑条纹（实机报的「BOTTOM OVERFLOWED BY 78 PIXELS」是它画的，不是布局
      //   坏了 78 像素）。
      // - `OverflowBox` 不报警，但它给子节点的约束是 **unconstrained**，`Row` 因此
      //   拿着无界约束参与命中测试，报 "Cannot hit test a render box with no size"。
      //
      // 所以用 `Stack` + `Positioned`：每个子节点都有确定的宽高（点击、双击缩放、
      // 手势全都落在实在的尺寸上），超出视口的部分由外层 `ClipRect` 裁掉 —— 与
      // neoview 的 `overflow: hidden` 等价，且不牵动任何「溢出即报警」的原语。
      final frameSize = frame.size;
      final alignment = presentation.fitMode.alignment;
      final panelWidth = contentWidth / items.length;
      final stripWidth = seamless ? frameSize.width : contentWidth;
      final stripX = switch (alignment) {
        Alignment.centerLeft => 0.0,
        Alignment.centerRight => containerWidth - stripWidth,
        _ => (containerWidth - stripWidth) / 2,
      };
      final stripY = (viewportHeight - frameSize.height) / 2;

      final placedPages = <Widget>[];
      var cursorX = 0.0;
      for (var slot = 0; slot < order.length; slot++) {
        final index = order[slot];
        final placedPage = frame.pages[index];
        final box = placedPage.boxSize;
        // 无缝：两张紧挨着排（游标一路累加）；非无缝：各自在自己的半宽格里居中。
        final double left;
        if (seamless) {
          left = stripX + cursorX;
          cursorX += box.width;
        } else {
          left = stripX + slot * panelWidth + (panelWidth - box.width) / 2;
        }
        placedPages.add(
          Positioned(
            left: left,
            top: stripY + (frameSize.height - box.height) / 2,
            width: box.width,
            height: box.height,
            child: _page(
              context: context,
              item: items[index],
              placed: placedPage,
              ownsSlotTexture: index == 0,
              slotIndex: slotIndex,
              cacheIndex: cacheIndices[index],
              comicId: comicId,
              from: from,
              presentation: presentation,
            ),
          ),
        );
      }

      return Container(
        color: backgroundColor,
        width: containerWidth,
        height: viewportHeight,
        child: ClipRect(
          child: Stack(clipBehavior: Clip.none, children: placedPages),
        ),
      );
    },
  );
}

/// 半页槽位的尺寸基准：宽折半、高不动。
///
/// 帧模型问的是「这一格要画的内容有多大」。拆分后一格只画半张图，还按整张的
/// 宽高比喂进去，算出来的 scale 会让半页只占到格子的一半宽 —— 左右各空一条，
/// 看起来像拆分没生效。高不变、宽减半正好就是半页该有的比例。
({Size cached, Size? intrinsic}) _sliceSizes(
  PageSlice slice, {
  required Size cached,
  required Size? intrinsic,
}) {
  if (!slice.isHalf) return (cached: cached, intrinsic: intrinsic);
  return (
    cached: Size(cached.width / 2, cached.height),
    intrinsic: intrinsic == null
        ? null
        : Size(intrinsic.width / 2, intrinsic.height),
  );
}

/// 用帧模型算这一帧的排布；null = 呈现层不参与。
///
/// ## 尺寸基准
///
/// 优先用**原始像素尺寸**：两张图并排时，各自的宽本来就该按各自的比例来，
/// 统一压成同一个宽度会让「宽度对齐」这一档永远算出 1 倍（无从生效）。
/// 只要有一页还没解出原始尺寸，就退回「每页都按 contentWidth」的近似基准 ——
/// 单页下两种基准铺出来**完全一样**（比例与基准无关：内容放大 k 倍，
/// 算出的 scale 就小 k 倍，落地的框大小不变），双页下只是暂时等宽。
/// `original` 例外：它要的就是绝对像素，没有原始尺寸只能不参与。
ReaderFrame? _frameOf({
  required List<({Size cached, Size? intrinsic})> sizes,
  required double contentWidth,
  required double viewportHeight,
  required ReaderPresentation presentation,
  ReaderFrameAxis axis = ReaderFrameAxis.page,
}) {
  if (sizes.isEmpty || contentWidth <= 0 || viewportHeight <= 0) return null;

  final intrinsics = sizes.map((size) => size.intrinsic).toList();
  final hasAllIntrinsics = intrinsics.every((size) => size != null);

  if (presentation.fitMode == ReaderFitMode.original && !hasAllIntrinsics) {
    return null;
  }

  final basis = <Size>[];
  for (var i = 0; i < sizes.length; i++) {
    if (hasAllIntrinsics) {
      basis.add(intrinsics[i]!);
      continue;
    }
    final cached = sizes[i].cached;
    if (cached.width <= 0 || cached.height <= 0) return null;
    basis.add(Size(contentWidth, contentWidth * cached.height / cached.width));
  }

  return ReaderFrame.of(
    intrinsicPages: basis,
    viewport: Size(contentWidth, viewportHeight),
    presentation: presentation,
    axis: axis,
  );
}

/// 这一格是不是当前槽位。
///
/// 只能按槽位号判 —— 拆分后同一页的两半共享一个 `localIndex`，交给
/// `ReadImageWidget` 自己按 `localIndex` 比 `currentSlot` 会把两半同时判成当前页，
/// 于是两个 `ImageSurface` 一起推那一唯一张纹理（红黄闪）。
/// 见 `ReadImageWidget.slotIsCurrent`。
bool _slotIsCurrent(BuildContext context, int slotIndex) =>
    context.select((ReaderCubit c) => c.state.currentSlot == slotIndex);

Widget _page({
  required BuildContext context,
  required ReadModeSlotItem item,
  required ReaderPlacedPage placed,
  required bool ownsSlotTexture,
  required int slotIndex,
  required int cacheIndex,
  required String comicId,
  required String from,
  required ReaderPresentation presentation,
}) {
  return buildReadModeImage(
    context: context,
    entry: item.entry,
    comicId: comicId,
    from: from,
    slotIndex: slotIndex,
    cacheIndex: cacheIndex,
    displayNumber: (item.entry.chapterPageIndex ?? 0) + 1,
    isColumn: false,
    imageAlignment: presentation.fitMode.alignment,
    placed: placed,
    slice: item.slice,
    ownsSlotTexture: ownsSlotTexture,
    slotIsCurrent: _slotIsCurrent(context, slotIndex),
  );
}

/// 呈现层不参与时的行模式铺排 —— 与改造前逐字一致。
Widget _legacyRowSlot({
  required BuildContext context,
  required int slotIndex,
  required List<ReadModeSlotItem> items,
  required List<int> cacheIndices,
  required double containerWidth,
  required double contentWidth,
  required Color backgroundColor,
  required bool isRtl,
  required String comicId,
  required String from,
  required bool seamless,
}) {
  final panelWidth = (contentWidth / math.max(1, items.length)).clamp(
    1.0,
    contentWidth,
  );
  // 无缝模式把两张图贴向中间边缘，避免各自居中后在接缝处留白。
  final leftAlignment = !seamless
      ? Alignment.center
      : (isRtl ? Alignment.centerLeft : Alignment.centerRight);
  final rightAlignment = !seamless
      ? Alignment.center
      : (isRtl ? Alignment.centerRight : Alignment.centerLeft);

  final children = <Widget>[];
  for (var i = 0; i < items.length; i++) {
    final alignment = items.length == 1
        ? Alignment.center
        : (i == 0
              ? (isRtl ? rightAlignment : leftAlignment)
              : (isRtl ? leftAlignment : rightAlignment));
    children.add(
      SizedBox(
        width: panelWidth,
        child: buildReadModeImage(
          context: context,
          entry: items[i].entry,
          comicId: comicId,
          from: from,
          slotIndex: slotIndex,
          cacheIndex: cacheIndices[i],
          displayNumber: (items[i].entry.chapterPageIndex ?? 0) + 1,
          isColumn: false,
          imageAlignment: alignment,
          slice: items[i].slice,
          ownsSlotTexture: i == 0,
          slotIsCurrent: _slotIsCurrent(context, slotIndex),
        ),
      ),
    );
  }

  final ordered = isRtl ? children.reversed.toList() : children;

  // 「顶部对齐」只属于双页无缝那一格：两张图要贴着顶边拼。
  // 单页（以及改造前的每一格）都是垂直居中，这里不能跟着一起改。
  final topAligned = seamless && items.length > 1;

  return Container(
    color: backgroundColor,
    width: containerWidth,
    alignment: topAligned ? Alignment.topCenter : Alignment.center,
    child: SizedBox(
      width: contentWidth,
      child: Row(
        crossAxisAlignment: topAligned
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: ordered,
      ),
    ),
  );
}

// ── 条漫 ──────────────────────────────────────────────────────────────────

Widget _buildColumnSingleImage({
  required BuildContext context,
  required int slotIndex,
  required ReadModeSlotItem item,
  required double containerWidth,
  required double contentWidth,
  required double viewportHeight,
  required ReaderPresentation presentation,
  required Color backgroundColor,
  required String comicId,
  required String from,
}) {
  final entry = item.entry;
  final cacheIndex = _resolveImageCacheIndex(entry, item.entryIndex);

  final trimLayout = context.read<ImageSizeCubit>().trimLayout;
  final trimEnabled = context.watchEffectiveReadSetting().autoTrimPageMargins;
  Widget buildSlot(
    BuildContext context,
  ) => BlocSelector<ImageSizeCubit, ImageSizeState, (Size, Size?, bool)>(
    selector: (state) => (
      state.getSizeValue(cacheIndex),
      state.getIntrinsic(cacheIndex),
      state.resolvedIndices.contains(cacheIndex),
    ),
    builder: (context, sizes) {
      final rect = trimEnabled
          ? trimLayout.rectFor(
              cacheIndex,
              AutoTrimSettings.options.value.cacheKey,
            )
          : null;
      final ratio = rect?.width ?? 1.0;
      final cached = Size(sizes.$1.width * ratio, sizes.$1.height);
      final intrinsic = sizes.$2 == null
          ? null
          : Size(sizes.$2!.width * ratio, sizes.$2!.height);
      final resolved = sizes.$3;
      final frame = (intrinsic == null && !resolved)
          ? null
          : _frameOf(
              sizes: [(cached: cached, intrinsic: intrinsic)],
              contentWidth: contentWidth,
              viewportHeight: viewportHeight,
              presentation: presentation,
              axis: ReaderFrameAxis.strip,
            );
      final placed = frame?.pages.first;

      // 长条滚动下「列表项多高」必须等于「这一节画多高」，否则节与节重叠。
      // 呈现层没参与时退回改造前那套按宽高比推的高度。
      final finalHeight =
          placed?.boxSize.height ??
          _resolveDisplayHeight(cachedSize: cached, targetWidth: contentWidth);

      final image = buildReadModeImage(
        context: context,
        entry: entry,
        comicId: comicId,
        from: from,
        slotIndex: slotIndex,
        cacheIndex: cacheIndex,
        displayNumber: (entry.chapterPageIndex ?? 0) + 1,
        isColumn: true,
        placed: placed,
      );

      return Container(
        color: backgroundColor,
        height: finalHeight,
        width: containerWidth,
        alignment: presentation.fitMode.alignment,
        child: placed == null
            ? SizedBox(width: contentWidth, height: finalHeight, child: image)
            : image,
      );
    },
  );
  if (!trimEnabled) return buildSlot(context);
  return ListenableBuilder(
    listenable: Listenable.merge([trimLayout, AutoTrimSettings.options]),
    builder: (context, _) => buildSlot(context),
  );
}

/// 条漫下的双页：仍走改造前的半宽格铺排。
///
/// 呈现层这一版**刻意不接**这条：条漫里一帧两页要同时满足「横向配对」与
/// 「纵向拼接」两个轴，`fit-height` 之类的语义在这里没有唯一正确的解释，
/// 硬造一个不如留空。横翻那条路（阅读时占绝大多数的一路）是全量支持的。
Widget _buildColumnDoublePageImage({
  required BuildContext context,
  required ReadModeDoublePageSlot slot,
  required int slotIndex,
  required double containerWidth,
  required double contentWidth,
  required Color backgroundColor,
  required bool isRtl,
  required String comicId,
  required String from,
}) {
  final left = slot.left;
  final right = slot.right;
  if (left == null && right == null) return const SizedBox.shrink();

  final panelWidth = (contentWidth / 2).clamp(1.0, contentWidth);

  final trimLayout = context.read<ImageSizeCubit>().trimLayout;
  final trimEnabled = context.watchEffectiveReadSetting().autoTrimPageMargins;
  Size trimmedSize(ReadModeSlotItem? item, Size size) {
    if (!trimEnabled || item == null) return size;
    final rect = trimLayout.rectFor(
      _resolveImageCacheIndex(item.entry, item.entryIndex),
      AutoTrimSettings.options.value.cacheKey,
    );
    return Size(size.width * (rect?.width ?? 1), size.height);
  }

  Widget buildSlot(BuildContext context) =>
      BlocSelector<ImageSizeCubit, ImageSizeState, (Size, Size)>(
        selector: (state) => (
          left != null
              ? state.getSizeValue(
                  _resolveImageCacheIndex(left.entry, left.entryIndex),
                )
              : const Size(0, 0),
          right != null
              ? state.getSizeValue(
                  _resolveImageCacheIndex(right.entry, right.entryIndex),
                )
              : const Size(0, 0),
        ),
        builder: (context, pairSize) {
          final leftHeight = left != null
              ? _resolveDisplayHeight(
                  cachedSize: trimmedSize(left, pairSize.$1),
                  targetWidth: panelWidth,
                )
              : 0.0;
          final rightHeight = right != null
              ? _resolveDisplayHeight(
                  cachedSize: trimmedSize(right, pairSize.$2),
                  targetWidth: panelWidth,
                )
              : 0.0;
          final rowHeight = math
              .max(leftHeight, rightHeight)
              .clamp(1.0, double.infinity);

          final current = _slotIsCurrent(context, slotIndex);
          final leftChild = SizedBox(
            width: panelWidth,
            height: rowHeight,
            child: left != null
                ? buildReadModeImage(
                    context: context,
                    entry: left.entry,
                    slotIsCurrent: current,
                    comicId: comicId,
                    from: from,
                    slotIndex: slotIndex,
                    cacheIndex: _resolveImageCacheIndex(
                      left.entry,
                      left.entryIndex,
                    ),
                    displayNumber: (left.entry.chapterPageIndex ?? 0) + 1,
                    isColumn: true,
                  )
                : const SizedBox.shrink(),
          );
          final rightChild = SizedBox(
            width: panelWidth,
            height: rowHeight,
            child: right != null
                ? buildReadModeImage(
                    context: context,
                    entry: right.entry,
                    slotIsCurrent: current,
                    ownsSlotTexture: left == null,
                    comicId: comicId,
                    from: from,
                    slotIndex: slotIndex,
                    cacheIndex: _resolveImageCacheIndex(
                      right.entry,
                      right.entryIndex,
                    ),
                    displayNumber: (right.entry.chapterPageIndex ?? 0) + 1,
                    isColumn: true,
                  )
                : const SizedBox.shrink(),
          );

          final children = isRtl
              ? [rightChild, leftChild]
              : [leftChild, rightChild];

          return Container(
            color: backgroundColor,
            width: containerWidth,
            height: rowHeight,
            alignment: Alignment.center,
            child: SizedBox(
              width: contentWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          );
        },
      );
  if (!trimEnabled) return buildSlot(context);
  return ListenableBuilder(
    listenable: Listenable.merge([trimLayout, AutoTrimSettings.options]),
    builder: (context, _) => buildSlot(context),
  );
}

int _resolveImageCacheIndex(ReadModeEntry entry, int fallbackIndex) {
  final localPageIndex = entry.chapterPageIndex;
  if (entry.type != ReadModeEntryType.image || localPageIndex == null) {
    return fallbackIndex;
  }
  return resolveStableSizeCacheIndex(
    chapterOrder: entry.chapterOrder,
    localPageIndex: localPageIndex,
  );
}

double _resolveDisplayHeight({
  required Size cachedSize,
  required double targetWidth,
}) {
  if (cachedSize.width <= 0 || cachedSize.height <= 0) {
    return 1;
  }

  if ((cachedSize.width - targetWidth).abs() < 0.1) {
    return cachedSize.height;
  }

  final aspectRatio = cachedSize.height / cachedSize.width;
  return (targetWidth * aspectRatio).clamp(1.0, double.infinity);
}
