import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:uuid/uuid.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/comic_simplify_entry/favorite_badge.dart';

/// 漫画封面卡片统一圆角：轻盈柔和，与 CalmCard 的 14/18 同族。
const double kComicCardBorderRadius = 10.0;

/// 漫画与文件夹列表卡片统一投影：
/// - 浅色模式下比全局 `shadowSm` 更清晰可辨，模糊半径收敛在行距范围内；
/// - 深色模式下提升暗部投影浓度，避免与深色底融为一体；
/// - 选中态增强浮起层级。
List<BoxShadow> buildComicCardShadow(
  BuildContext context, {
  bool selected = false,
}) {
  final c = context.calm;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (selected) {
    return [
      BoxShadow(
        color: c.shadowColor.withValues(alpha: isDark ? 0.42 : 0.16),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
      BoxShadow(
        color: c.shadowColor.withValues(alpha: isDark ? 0.24 : 0.07),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
    ];
  }
  return [
    BoxShadow(
      color: c.shadowColor.withValues(alpha: isDark ? 0.32 : 0.10),
      blurRadius: 10,
      offset: const Offset(0, 3),
    ),
    BoxShadow(
      color: c.shadowColor.withValues(alpha: isDark ? 0.18 : 0.05),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];
}

class ComicFixedSizeHorizontalList extends StatelessWidget {
  final List<ComicSimplifyEntryInfo> entries;
  final double spacing; // 卡片之间的横向间距
  final double itemWidth; // 卡片固定宽度
  final bool roundedCorner; // 是否有圆角
  final bool useRandomImageKey;

  const ComicFixedSizeHorizontalList({
    super.key,
    required this.entries,
    this.spacing = 10.0, // 默认间距设为 10
    this.itemWidth = 200, // 固定宽度，不随窗口宽高比变化
    this.roundedCorner = true,
    this.useRandomImageKey = false,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    // 使用固定的宽高，避免在 Windows 桌面端拖动窗口时因
    // MediaQuery.orientation 随宽高比切换而导致高度跳变
    final double itemHeight = itemWidth / 0.75;

    // 预留垂直阴影空间，避免横向 ListView 默认裁切上下投影。
    return SizedBox(
      height: itemHeight + 14,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final info = entries[index];

          // 过滤无数据的情况
          if (info.title == "无数据") {
            return const SizedBox.shrink();
          }

          return Builder(
            builder: (cardContext) => Padding(
              padding: EdgeInsets.only(right: spacing),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _navigateToComicInfo(cardContext, info),
                child: SizedBox(
                  width: itemWidth,
                  height: itemHeight,
                  child: _buildCoverWithTitle(
                    info,
                    itemWidth,
                    itemHeight,
                    useRandomImageKey
                        ? ValueKey('cover-${const Uuid().v4()}')
                        : ValueKey(
                            'cover-${info.from}:${info.id}:${info.path}',
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCoverWithTitle(
    ComicSimplifyEntryInfo info,
    double width,
    double height,
    Key coverKey,
  ) {
    return CoverWidget(
      showCardFrame: true,
      key: coverKey,
      fileServer: info.fileServer,
      path: info.path,
      id: info.id,
      pictureType: info.pictureType,
      from: info.from,
      roundedCorner: roundedCorner,
      width: width,
      height: height,
      foreground: Stack(
        children: [
          _CoverCaption(title: info.title),
          Positioned(
            left: 6,
            top: 6,
            child: ComicFavoriteBadge(from: info.from, comicId: info.id),
          ),
        ],
      ),
    );
  }

  // 点击跳转逻辑 (需要把当前的 info 传进来)
  void _navigateToComicInfo(BuildContext context, ComicSimplifyEntryInfo info) {
    final pluginId = (info.source.trim().isNotEmpty ? info.source : info.from)
        .trim();
    if (pluginId.isEmpty) return;
    context.pushRoute(
      ComicInfoRoute(
        coverFlight: CoverWidget.flightFrom(context, title: info.title),
        comicId: info.id,
        type: ComicEntryType.normal,
        from: pluginId,
      ),
    );
  }
}

class ComicSimplifyEntry extends StatelessWidget {
  final ComicSimplifyEntryInfo info;
  final ComicEntryType type;
  final VoidCallback? refresh;
  final ValueChanged<String>? onDeleteSuccess;
  final ValueChanged<ComicSimplifyEntryInfo>? onTapOverride;
  final void Function(
    ComicSimplifyEntryInfo info,
    LongPressStartDetails details,
  )?
  onLongPressOverride;
  final void Function(ComicSimplifyEntryInfo info, TapDownDetails details)?
  onSecondaryTapDown;
  final bool isSelected;
  final bool selectionMode;
  final bool isHighlighted;

  /// 游标揭示模式：其他条目被压暗（锚点高亮、其余盖半透明黑）。
  final bool dimmed;
  final bool topPadding;
  final bool roundedCorner;
  final String? collectionTargetId;
  final String? collectionTargetName;
  final bool detailed;

  /// 一键下载入口（目前只给收藏页用）。
  ///
  /// 单本下载要选章节 + 选目标文件夹，卡片上只留一个轻量触发点，
  /// 真正的流程由调用方在收藏页内完成，不跳详情页。
  final VoidCallback? onDownload;

  const ComicSimplifyEntry({
    super.key,
    required this.info,
    required this.type,
    this.refresh,
    this.onDeleteSuccess,
    this.onTapOverride,
    this.onLongPressOverride,
    this.onSecondaryTapDown,
    this.isSelected = false,
    this.selectionMode = false,
    this.isHighlighted = false,
    this.dimmed = false,
    this.topPadding = true,
    this.roundedCorner = true,
    this.detailed = false,
    this.collectionTargetId,
    this.collectionTargetName,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    if (info.title == "无数据") {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final onTapHandler = onTapOverride;
            if (onTapHandler != null) {
              onTapHandler(info);
              return;
            }
            _navigateToComicInfo(context);
          },
          onLongPressStart: (details) {
            final onLongPressHandler = onLongPressOverride;
            if (onLongPressHandler != null) {
              onLongPressHandler(info, details);
              return;
            }
            if (type != ComicEntryType.normal) {
              _showDeleteDialog(context);
            }
          },
          onSecondaryTapDown: (details) {
            onSecondaryTapDown?.call(info, details);
          },
          child: detailed
              ? _buildDetailedRow(context, constraints.maxWidth)
              : _buildCoverGrid(context, constraints.maxWidth),
        );
      },
    );
  }

  Widget _buildCoverGrid(BuildContext context, double width) {
    final height = width / 0.75;
    return SizedBox(
      width: width,
      height: height,
      child: _buildCoverWithTitle(context, width, height),
    );
  }

  Widget _buildDetailedRow(BuildContext context, double width) {
    // 无 Tooltip：移动端长按会先弹 Tooltip 再弹菜单，跟网格模式行为对不齐；
    // 标题本来就是 1 行省略，桌面端不需要悬浮提示。
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: _DetailedRowBody(
        info: info,
        width: width,
        isSelected: isSelected,
        selectionMode: selectionMode,
        isHighlighted: isHighlighted,
        showFavoriteBadge: type != ComicEntryType.favorite,
        onDownload: selectionMode ? null : onDownload,
      ),
    );
  }

  Widget _buildCoverWithTitle(
    BuildContext context,
    double width,
    double height,
  ) {
    final selected = (isSelected && selectionMode) || isHighlighted;
    final badgeVisible = selectionMode || isHighlighted;
    return CoverWidget(
      showCardFrame: true,
      selected: selected,
      fileServer: info.fileServer,
      path: info.path,
      id: info.id,
      pictureType: info.pictureType,
      from: info.from,
      width: width,
      height: height,
      roundedCorner: roundedCorner,
      foreground: Stack(
        children: [
          // 游标揭示时压暗非锚点封面，让锚点一眼可见。
          if (dimmed)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  color: Colors.black.withValues(alpha: 0.45),
                ),
              ),
            ),
          _CoverCaption(title: info.title),
          // 徽章常驻，用缩放+淡出控制显隐：进入多选模式时所有徽章
          // 同时淡入，比凭空 if 出来少一次整表闪。
          Positioned(
            top: 8,
            right: 8,
            child: CalmSelectionBadge(
              visible: badgeVisible,
              selected: selected,
            ),
          ),
          if (type != ComicEntryType.favorite)
            Positioned(
              left: 6,
              top: 6,
              child: ComicFavoriteBadge(from: info.from, comicId: info.id),
            ),
        ],
      ),
    );
  }

  void _navigateToComicInfo(BuildContext context) {
    final pluginId = (info.source.trim().isNotEmpty ? info.source : info.from)
        .trim();
    if (pluginId.isEmpty) return;
    context.pushRoute(
      ComicInfoRoute(
        coverFlight: CoverWidget.flightFrom(context, title: info.title),
        comicId: info.id,
        type: type,
        from: pluginId,
        collectionTargetId: collectionTargetId,
        collectionTargetName: collectionTargetName,
      ),
    );
  }

  Future<void> _showDeleteDialog(BuildContext context) async {
    final (title, content) = _getDialogContent();
    if (title.isEmpty) {
      return;
    }

    final confirmed = await showCalmDialog<bool>(
      context,
      title: title,
      icon: Icons.delete_outline_rounded,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        content,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.confirm,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed != true || !context.mounted) return;
    await _handleDeleteAction(context);
  }

  (String, String) _getDialogContent() {
    logger.d(type);
    switch (type) {
      case ComicEntryType.favorite:
        return (
          t.comicEntry.deleteFavorite,
          t.comicEntry.deleteFavoriteConfirm(
            title: info.title.let(convertChineseForDisplay),
          ),
        );
      case ComicEntryType.history:
        return (
          t.comicEntry.deleteHistory,
          t.comicEntry.deleteHistoryConfirm(
            title: info.title.let(convertChineseForDisplay),
          ),
        );
      case ComicEntryType.download:
        return (
          t.comicEntry.deleteDownload,
          t.comicEntry.deleteDownloadConfirm(
            title: info.title.let(convertChineseForDisplay),
          ),
        );
      default:
        return ("", "");
    }
  }

  Future<void> _handleDeleteAction(BuildContext context) async {
    try {
      if (type == ComicEntryType.history) {
        await _deleteHistory();
      } else if (type == ComicEntryType.download) {
        await _deleteDownload();
      } else if (type == ComicEntryType.favorite) {
        await _deleteFavorite();
      }
      final deletedKey = '${info.from.trim()}:${info.id}';
      if (onDeleteSuccess != null) {
        onDeleteSuccess!(deletedKey);
      } else {
        refresh?.call();
      }
    } catch (e, s) {
      logger.e('删除失败', error: e, stackTrace: s);
      showErrorToast(t.comicEntry.deleteFailed);
    }
  }

  Future<void> _deleteHistory() async {
    final uniqueKey = '${info.from.trim()}:${info.id}';
    await database.histories.markDeletedByKey(uniqueKey);
  }

  Future<void> _deleteDownload() async {
    final uniqueKey = '${info.from.trim()}:${info.id}';
    final temp = await database.downloads.getByKey(uniqueKey);

    if (temp != null) {
      await database.downloads.removeById(temp.id);
      await _deleteDownloadDirectory(info.id);
    }
  }

  Future<void> _deleteFavorite() async {
    final uniqueKey = '${info.from.trim()}:${info.id}';
    await database.favorites.markDeletedByKey(uniqueKey);
  }

  Future<void> _deleteDownloadDirectory(String id) async {
    try {
      await deleteComicDownloadDirectory(info.from, id);
      logger.d('目录已成功删除: $id');
    } catch (e) {
      logger.e('删除目录时发生错误: $e');
      throw Exception('删除目录失败');
    }
  }
}

/// 原卡片和转场共用标题渐变；圆角由封面统一裁切。
class _CoverCaption extends StatelessWidget {
  const _CoverCaption({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.transparent, Colors.black.withValues(alpha: .72)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .85],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 22, 6, 6),
          child: Text(
            convertChineseForDisplay(title),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.start,
            style: TextStyle(
              color: Colors.white,
              fontSize: context.calmMetrics.caption,
              fontWeight: FontWeight.w500,
              height: 1.3,
              // Impeller 下 CJK 文字带 blurRadius > 0 的阴影会触发大量离屏模糊 RenderPass。
              shadows: const [
                Shadow(
                  offset: Offset(0, 1),
                  blurRadius: 0,
                  color: Color(0x80000000),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailedRowBody extends StatelessWidget {
  const _DetailedRowBody({
    required this.info,
    required this.width,
    required this.isSelected,
    required this.selectionMode,
    this.isHighlighted = false,
    this.showFavoriteBadge = true,
    this.onDownload,
  });

  final ComicSimplifyEntryInfo info;
  final double width;
  final bool isSelected;
  final bool selectionMode;
  final bool isHighlighted;
  final bool showFavoriteBadge;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final selected = (isSelected && selectionMode) || isHighlighted;
    // Venera 式简洁风：透明底、无边框；hover 只给一层极淡底色。
    final pills = info.metadata
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width > kDetailRowMaxWidth ? kDetailRowMaxWidth : width,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: buildComicCardShadow(context, selected: selected),
          ),
          // 选中边框常驻（浅边/主色切换）+ 隐式动画：进入多选模式时
          // 边框层本来就存在，不会闪；同时与详情模式文件夹保持统一卡片轮廓。
          foregroundDecoration: BoxDecoration(
            border: Border.all(
              color: selected ? c.accent : c.border,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CoverWidget(
                  fileServer: info.fileServer,
                  path: info.path,
                  id: info.id,
                  pictureType: info.pictureType,
                  from: info.from,
                  cornerRadius: 8,
                  width: 114,
                  height: 153,
                  foreground: Stack(
                    children: [
                      Positioned(
                        left: 6,
                        top: 6,
                        child: ComicFavoriteBadge(
                          from: info.from,
                          comicId: info.id,
                          visible: showFavoriteBadge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.title.let(convertChineseForDisplay),
                      style: TextStyle(
                        fontSize: m.sectionTitle,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                        height: 1.3,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (info.author.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        info.author.let(convertChineseForDisplay),
                        style: TextStyle(
                          fontSize: m.label,
                          color: c.text2,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (pills.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final pill in pills) _DetailPill(label: pill),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (onDownload != null) ...[
                const SizedBox(width: 6),
                CalmIconButton(
                  icon: Icons.download_outlined,
                  tooltip: t.download.downloadChapters,
                  onPressed: onDownload,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 状态/分类小胶囊：柔和底色 + 次级文字色，轻盈不抢镜。
class _DetailPill extends StatelessWidget {
  const _DetailPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.let(convertChineseForDisplay),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textHeightBehavior: kCalmTextHeightBehavior,
        strutStyle: calmStrut(m.micro),
        style: TextStyle(
          fontSize: m.micro,
          fontWeight: FontWeight.w500,
          color: c.text2,
          height: 1.2,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
    );
  }
}
