import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart' show VenireAdaptiveSheet, VenireDivider;
/// 阅读器图片长按上下文菜单（对齐 Ptilo `3e97ed4b7` + `842721bb2` + `d1aa749e9`）：
/// - 保留全屏原图查看（`FullRouteImageRoute`）；
/// - 当存在超分 / 译文增强图时支持一键拉起交互式分屏对比查看器；
/// - 若当前页面来自外部源（如 Ptilo），直接展示收藏 / Keep / 稍后再看 / 下载原图 / 画师 / 标签等源侧动作。
Future<void> showReaderImageContextMenu(
  BuildContext context, {
  required String imagePath,
  String? originalPath,
  required String source,
  required String comicId,
}) {
  final externalEntry = ExternalReaderMediaRegistry.instance.lookup(
    source,
    comicId,
  );
  final hasCompare =
      originalPath != null &&
      originalPath.isNotEmpty &&
      originalPath != imagePath;

  return VenireAdaptiveSheet.show<void>(
    context: context,
    fitsContent: true,
    builder: (sheetContext, _) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const GlyphIcon(AppGlyphs.fullscreen),
              title: const Text('全屏查看当前页'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.pushRoute(FullRouteImageRoute(imagePath: imagePath));
              },
            ),
            ListTile(
              leading: const GlyphIcon(AppGlyphs.flip),
              title: Text(hasCompare ? '原图 / 增强结果分屏对比' : '分屏细节对比查看器'),
              subtitle: Text(hasCompare ? '左右拖拽对比原图与当前超分/译文画面' : '打开交互式分屏细节检视'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                showReaderImageCompareDialog(
                  context,
                  originalPath: originalPath ?? imagePath,
                  enhancedPath: imagePath,
                  enhancedLabel: hasCompare ? '增强 / 译文' : '当前画面',
                );
              },
            ),
            if (externalEntry?.onDownload != null)
              ListTile(
                leading: const GlyphIcon(AppGlyphs.download),
                title: Text(source == 'webpage'
                    ? t.reader.readWhileDownloading
                    : t.comicInfo.download),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  try {
                    final ok = await externalEntry!.onDownload!();
                    if (context.mounted) {
                      showInfoToast(
                        !ok
                            ? t.error.downloadFailed
                            : source == 'webpage'
                            ? t.download.notificationCompleteTitle
                            : t.download.statusWaiting,
                        context: context,
                      );
                    }
                  } catch (_) {
                    if (context.mounted)
                      showInfoToast(t.error.downloadFailed, context: context);
                  }
                },
              ),
            if (externalEntry?.onToggleBookmark != null)
              ListTile(
                leading: const VenireAutoGlyphIcon.fromIconData(Icons.favorite_outline_rounded),
                title: const Text('切换收藏状态'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final next = await externalEntry!.onToggleBookmark!();
                  if (context.mounted) {
                    showInfoToast(next ? '已收藏' : '已取消收藏', context: context);
                  }
                },
              ),
            if (externalEntry?.onToggleKeep != null)
              ListTile(
                leading: const GlyphIcon(AppGlyphs.bookmark),
                title: const Text('切换留存 (Keep)'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final next = await externalEntry!.onToggleKeep!();
                  if (context.mounted) {
                    showInfoToast(
                      next ? '已加入 Keep' : '已移出 Keep',
                      context: context,
                    );
                  }
                },
              ),
            if (externalEntry?.onToggleWatchLater != null)
              ListTile(
                leading: const GlyphIcon(AppGlyphs.clock),
                title: const Text('切换稍后再看'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final next = await externalEntry!.onToggleWatchLater!();
                  if (context.mounted) {
                    showInfoToast(
                      next ? '已加入稍后再看' : '已移出稍后再看',
                      context: context,
                    );
                  }
                },
              ),
            if (externalEntry?.onOpenAuthor != null)
              ListTile(
                leading: const GlyphIcon(AppGlyphs.account),
                title: Text(
                  (externalEntry!.artistName ?? '').trim().isNotEmpty
                      ? '打开画师：${externalEntry.artistName}'
                      : '打开画师工作区',
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  externalEntry.onOpenAuthor?.call();
                  Navigator.maybePop(context);
                },
              ),
            if (externalEntry?.onOpenInBubble != null)
              ListTile(
                leading: const GlyphIcon(AppGlyphs.apps),
                title: const Text('在气泡中打开'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  externalEntry!.onOpenInBubble?.call();
                  Navigator.maybePop(context);
                },
              ),
            if (externalEntry != null &&
                externalEntry.tags.isNotEmpty &&
                externalEntry.onOpenTag != null) ...[
              const VenireDivider(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in externalEntry.tags.take(12))
                        ActionChip(
                          label: Text('#$tag'),
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            externalEntry.onOpenTag?.call(tag);
                            Navigator.maybePop(context);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// 交互式左右分屏对比弹窗（对齐 Ptilo `PtiloAiCompareViewer.kt` / `842721bb2`）。
Future<void> showReaderImageCompareDialog(
  BuildContext context, {
  required String originalPath,
  required String enhancedPath,
  String enhancedLabel = '增强结果',
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 660),
        child: _ReaderImageCompareBody(
          originalPath: originalPath,
          enhancedPath: enhancedPath,
          enhancedLabel: enhancedLabel,
          onClose: () => Navigator.of(dialogContext).pop(),
        ),
      ),
    ),
  );
}

class _ReaderImageCompareBody extends StatefulWidget {
  const _ReaderImageCompareBody({
    required this.originalPath,
    required this.enhancedPath,
    required this.enhancedLabel,
    required this.onClose,
  });

  final String originalPath;
  final String enhancedPath;
  final String enhancedLabel;
  final VoidCallback onClose;

  @override
  State<_ReaderImageCompareBody> createState() =>
      _ReaderImageCompareBodyState();
}

class _ReaderImageCompareBodyState extends State<_ReaderImageCompareBody> {
  double _splitFraction = 0.5;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(AppGlyphs.flip, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '原图 / ${widget.enhancedLabel}分屏对比',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: widget.onClose,
                icon: const GlyphIcon(AppGlyphs.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth.clamp(1.0, double.infinity);
                final splitX = (w * _splitFraction).clamp(0.0, w);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) {
                    setState(() {
                      _splitFraction = ((splitX + d.delta.dx) / w).clamp(
                        0.05,
                        0.95,
                      );
                    });
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: ColoredBox(
                      color: Colors.black,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(widget.enhancedPath),
                            fit: BoxFit.contain,
                          ),
                          ClipRect(
                            clipper: _SplitRectClipper(_splitFraction),
                            child: Image.file(
                              File(widget.originalPath),
                              fit: BoxFit.contain,
                            ),
                          ),
                          Positioned(
                            left: splitX - 1.5,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              width: 3,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                          Positioned(
                            left: (splitX - 18).clamp(0.0, w - 36),
                            top: (constraints.maxHeight / 2) - 18,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: GlyphIcon(AppGlyphs.resize, size: 18, color: scheme.onPrimaryContainer),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            top: 12,
                            child: _SplitBadge(
                              label: '原图 (${(_splitFraction * 100).round()}%)',
                            ),
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: _SplitBadge(label: widget.enhancedLabel),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final preset in const [0.25, 0.5, 0.75]) ...[
                ChoiceChip(
                  label: Text('${(preset * 100).round()}%'),
                  selected: (_splitFraction - preset).abs() < 0.03,
                  onSelected: (_) => setState(() => _splitFraction = preset),
                ),
                const SizedBox(width: 8),
              ],
              const Spacer(),
              Text(
                '左右拖拽分割线实时比对',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SplitRectClipper extends CustomClipper<Rect> {
  const _SplitRectClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(_SplitRectClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _SplitBadge extends StatelessWidget {
  const _SplitBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
