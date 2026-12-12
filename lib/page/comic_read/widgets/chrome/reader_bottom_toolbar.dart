import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        VenireMoreMenuItem;
import 'package:venire_shapes/venire_shapes.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/model/reader_toolbar_customization.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/workspace/mobile/reader_info_sheet.dart';

/// 阅读操作与钉住直接停靠在浮动工具栏，辅助动作收进「更多」菜单。
///
/// 采用 Venire [ConnectedButtonGroup] 连接按钮组 + [VenireShapedButton] 随机几何形状，
/// 并接入 [ReaderToolbarCustomizationStore] 支持自定义排序与显隐/收纳。
class ReaderBottomToolbar extends StatelessWidget {
  const ReaderBottomToolbar({
    super.key,
    required this.previousChapter,
    required this.nextChapter,
    required this.selectChapter,
    required this.openSettings,
    required this.goHome,
    required this.toggleThumbnails,
    required this.togglePinned,
    required this.thumbnailsVisible,
    required this.pinned,
    this.hideChapterControls = false,
    this.leadingActions,
    this.compact = false,
    this.buttonSize,
    this.onOpenToolbarCustomizer,
  });

  final VoidCallback? previousChapter;
  final VoidCallback? nextChapter;
  final VoidCallback? selectChapter;
  final VoidCallback openSettings;
  final VoidCallback goHome;
  final VoidCallback? toggleThumbnails;
  final VoidCallback togglePinned;
  final bool thumbnailsVisible;
  final bool pinned;

  /// 单话外部源（如 Ptilo 单图/短漫）无上下章概念时，隐藏占位的灰色章节按钮。
  final bool hideChapterControls;

  /// 移动端窄屏下由外部源下沉至底栏拇指区的高频操作组（收藏/Keep/画师等）。
  final Widget? leadingActions;

  /// 窄屏紧凑档（44dp 按钮与更轻的内边距），降低底栏视觉压迫感。
  final bool compact;

  /// 显式覆写按钮见方尺寸（如超窄屏承接外部源操作时与前导按钮保持同高 40dp）。
  final double? buttonSize;

  /// 打开阅读器工具栏自定义面板的回调。
  final VoidCallback? onOpenToolbarCustomizer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ReaderToolbarCustomizationStore.instance,
      builder: (context, _) => _buildToolbar(
        context,
        ReaderToolbarCustomizationStore.instance.value,
      ),
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    ReaderToolbarCustomization customization,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedButtonSize = buttonSize ?? (compact ? 44.0 : 48.0);
    final hasLeading = leadingActions != null;
    // 移动端顶栏第一行已常驻醒目的设置入口；底栏承接外部源操作时设置钮自动移入更多菜单。
    final autoOverflowSettings = hasLeading && compact;

    final connectedItems = <ConnectedButtonItem>[];
    final overflowMenu = <VenireMoreMenuItem>[];
    var showProminentSettings = false;

    for (final rule in customization.normalizedBottomBarItems) {
      if (rule.placement == ReaderToolbarItemPlacement.hidden) continue;
      final isOverflow = rule.placement == ReaderToolbarItemPlacement.overflow;

      switch (rule.id) {
        case ReaderBottomBarActionIds.prevChapter:
          if (hideChapterControls) continue;
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.skipPrevious, size: 18),
                label: t.reader.previousChapter,
                onPressed: previousChapter,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.skipPrevious, size: 19),
                tooltip: t.reader.previousChapter,
                enabled: previousChapter != null,
                onPressed: previousChapter,
              ),
            );
          }
        case ReaderBottomBarActionIds.chapterList:
          if (hideChapterControls) continue;
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.layoutList, size: 18),
                label: t.reader.selectChapter,
                onPressed: selectChapter,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.layoutList, size: 19),
                tooltip: t.reader.selectChapter,
                enabled: selectChapter != null,
                onPressed: selectChapter,
              ),
            );
          }
        case ReaderBottomBarActionIds.settings:
          if (isOverflow || autoOverflowSettings) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.sliders, size: 18),
                label: t.reader.settings,
                onPressed: openSettings,
              ),
            );
          } else {
            showProminentSettings = true;
          }
        case ReaderBottomBarActionIds.nextChapter:
          if (hideChapterControls) continue;
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.skipNext, size: 18),
                label: t.reader.nextChapter,
                onPressed: nextChapter,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.skipNext, size: 19),
                tooltip: t.reader.nextChapter,
                enabled: nextChapter != null,
                onPressed: nextChapter,
              ),
            );
          }
        case ReaderBottomBarActionIds.thumbnails:
          if (toggleThumbnails == null) continue;
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.photos, size: 18),
                label: thumbnailsVisible
                    ? t.reader.thumbnailStripCollapse
                    : t.reader.thumbnailStripExpand,
                checked: thumbnailsVisible,
                onPressed: toggleThumbnails,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.photos, size: 19),
                tooltip: thumbnailsVisible
                    ? t.reader.thumbnailStripCollapse
                    : t.reader.thumbnailStripExpand,
                selected: thumbnailsVisible,
                onPressed: toggleThumbnails,
              ),
            );
          }
        case ReaderBottomBarActionIds.pinBottomBar:
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.pin, size: 18),
                label: pinned
                    ? t.reader.unpinBottomBar
                    : t.reader.pinBottomBar,
                checked: pinned,
                onPressed: togglePinned,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.pin, size: 19),
                tooltip: pinned
                    ? t.reader.unpinBottomBar
                    : t.reader.pinBottomBar,
                selected: pinned,
                onPressed: togglePinned,
              ),
            );
          }
        case ReaderBottomBarActionIds.goHome:
          if (isOverflow) {
            overflowMenu.add(
              VenireMoreMenuItem(
                leading: const GlyphIcon(AppGlyphs.home, size: 18),
                label: t.reader.backToHome,
                onPressed: goHome,
              ),
            );
          } else {
            connectedItems.add(
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.home, size: 19),
                tooltip: t.reader.backToHome,
                onPressed: goHome,
              ),
            );
          }
      }
    }

    // 移动端上下文信息面板 + 工具栏自定义入口常驻尾部「更多」菜单。
    overflowMenu.add(
      VenireMoreMenuItem(
        leading: const GlyphIcon(AppGlyphs.info, size: 18),
        label: t.workspace.infoSheetEntry,
        dividerBefore: overflowMenu.isNotEmpty,
        onPressed: () => showReaderInfoBottomSheet(context),
      ),
    );
    overflowMenu.add(
      VenireMoreMenuItem(
        leading: const GlyphIcon(AppGlyphs.gridPlus, size: 18),
        label: '自定义工具栏',
        onPressed: onOpenToolbarCustomizer ?? openSettings,
      ),
    );

    final connectedGroup = ConnectedButtonGroup(
      height: resolvedButtonSize,
      size: resolvedButtonSize <= 40
          ? ConnectedButtonSize.m
          : ConnectedButtonSize.l,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      items: connectedItems,
      overflowMenuItems: overflowMenu,
      overflowTooltip: t.common.more,
      overflowIcon: Icons.more_vert_rounded,
    );

    return ActionBubbleRegion(
      child: Material(
        color: scheme.surfaceContainerLow,
        elevation: 3,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: hasLeading ? 6 : 4,
            vertical: 4,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasLeading) ...[
                  leadingActions!,
                  Container(
                    width: 1,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ],
                if (showProminentSettings) ...[
                  VenireShapedButton(
                    icon: const GlyphIcon(AppGlyphs.sliders, size: 20),
                    tooltip: t.reader.settings,
                    onPressed: openSettings,
                    size: resolvedButtonSize,
                    surface: VenireShapeSurface.mediaAccent,
                    salt: 2,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 6),
                ],
                connectedGroup,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
