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

/// 漫画封面卡片统一圆角：轻盈柔和，与 CalmCard 的 14/18 同族。
const double kComicCardBorderRadius = 10.0;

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

    // 最外层需要限制高度，否则横向 ListView 会报错
    return SizedBox(
      height: itemHeight,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final info = entries[index];

          // 过滤无数据的情况
          if (info.title == "无数据") {
            return const SizedBox.shrink();
          }

          return Padding(
            padding: EdgeInsets.only(right: spacing),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _navigateToComicInfo(context, info),
              child: SizedBox(
                width: itemWidth,
                height: itemHeight,
                child: _buildCoverWithTitle(
                  context,
                  info,
                  itemWidth,
                  itemHeight,
                  useRandomImageKey
                      ? ValueKey('cover-${const Uuid().v4()}')
                      : ValueKey('cover-${info.from}:${info.id}:${info.path}'),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCoverWithTitle(
    BuildContext context,
    ComicSimplifyEntryInfo info,
    double width,
    double height,
    Key coverKey,
  ) {
    final m = context.calmMetrics;
    final circular = roundedCorner ? kComicCardBorderRadius : 0.0;
    final titleText = info.title.let(convertChineseForDisplay);
    return Stack(
      children: [
        // 1. 底层封面图
        CoverWidget(
          key: coverKey,
          fileServer: info.fileServer,
          path: info.path,
          id: info.id,
          pictureType: info.pictureType,
          from: info.from,
          roundedCorner: roundedCorner,
          width: width,
          height: height,
        ),

        // 2. 顶部阴影与标题
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(
              // 封面图上的文字遮罩：从透明平滑过渡到深底，克制不透黑。
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.62),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.85],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(circular),
                bottomRight: Radius.circular(circular),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(6.0, 22.0, 6.0, 6.0),
            child: Text(
              titleText,
              style: TextStyle(
                color: Colors.white,
                fontSize: m.caption,
                fontWeight: FontWeight.w500,
                height: 1.3,
                shadows: const [
                  Shadow(
                    offset: Offset(0, 1),
                    blurRadius: 2,
                    color: Color(0x80000000),
                  ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.start,
            ),
          ),
        ),
      ],
    );
  }

  // 点击跳转逻辑 (需要把当前的 info 传进来)
  void _navigateToComicInfo(BuildContext context, ComicSimplifyEntryInfo info) {
    final pluginId = (info.source.trim().isNotEmpty ? info.source : info.from)
        .trim();
    if (pluginId.isEmpty) return;
    context.pushRoute(
      ComicInfoRoute(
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
      ),
    );
  }

  Widget _buildCoverWithTitle(
    BuildContext context,
    double width,
    double height,
  ) {
    final c = context.calm;
    final m = context.calmMetrics;
    final circular = roundedCorner ? kComicCardBorderRadius : 0.0;
    final selected = (isSelected && selectionMode) || isHighlighted;
    final badgeVisible = selectionMode || isHighlighted;
    final titleText = info.title.let(convertChineseForDisplay);
    return ClipRRect(
      borderRadius: BorderRadius.circular(circular),
      // 选中边框常驻（透明/主色切换）+ 隐式动画：进入多选模式时边框层
      // 本来就存在，只是颜色从透明变过来，不会出现整表同时弹边框的闪。
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        foregroundDecoration: BoxDecoration(
          border: Border.all(
            color: selected ? c.accent : Colors.transparent,
            width: 3,
          ),
          borderRadius: BorderRadius.circular(circular),
        ),
        child: Stack(
          children: [
            CoverWidget(
              fileServer: info.fileServer,
              path: info.path,
              id: info.id,
              pictureType: info.pictureType,
              from: info.from,
              width: width,
              height: height,
            ),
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
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  // 底部标题遮罩：平滑克制，不把整张封面压成黑块。
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.62),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.85],
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(circular),
                    bottomRight: Radius.circular(circular),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(6.0, 22.0, 6.0, 6.0),
                child: Text(
                  titleText,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: m.caption,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    shadows: const [
                      Shadow(
                        offset: Offset(0, 1),
                        blurRadius: 2,
                        color: Color(0x80000000),
                      ),
                    ],
                  ),
                  maxLines: 3, // 最多显示3行
                  overflow: TextOverflow.ellipsis, // 超出部分显示省略号
                  textAlign:
                      TextAlign.start, // 文字对齐方式，也可以用 TextAlign.center 居中显示
                ),
              ),
            ),
            // 徽章常驻，用缩放+淡出控制显隐：进入多选模式时所有徽章
            // 同时淡入，比凭空 if 出来少一次整表闪。
            Positioned(
              top: 8,
              right: 8,
              child: AnimatedScale(
                scale: badgeVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: badgeVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    width: m.isMobile ? 32 : 28,
                    height: m.isMobile ? 32 : 28,
                    decoration: BoxDecoration(
                      color: selected
                          ? c.accent
                          : c.surface.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? c.surface : c.border,
                        width: 1.5,
                      ),
                      boxShadow: c.shadowSm,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        selected
                            ? Icons.check_rounded
                            : Icons.radio_button_unchecked,
                        key: ValueKey(isSelected),
                        color: selected ? c.accentFg : c.text3,
                        size: m.isMobile ? 20 : 17,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToComicInfo(BuildContext context) {
    final pluginId = (info.source.trim().isNotEmpty ? info.source : info.from)
        .trim();
    if (pluginId.isEmpty) return;
    context.pushRoute(
      ComicInfoRoute(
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

class _DetailedRowBody extends StatelessWidget {
  const _DetailedRowBody({
    required this.info,
    required this.width,
    required this.isSelected,
    required this.selectionMode,
    this.isHighlighted = false,
  });

  final ComicSimplifyEntryInfo info;
  final double width;
  final bool isSelected;
  final bool selectionMode;
  final bool isHighlighted;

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
            boxShadow: c.shadowSm,
          ),
          // 选中边框常驻（透明/主色切换）+ 隐式动画：进入多选模式时
          // 边框层本来就存在，只是颜色从透明变过来，不闪。
          // 书签揭示的高亮走同一层（网格模式同逻辑）。
          foregroundDecoration: BoxDecoration(
            border: Border.all(
              color: selected ? c.accent : Colors.transparent,
              width: 2,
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
                  roundedCorner: false,
                  width: 114,
                  height: 153,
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
