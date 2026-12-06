import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/expressive/expressive_icon_button.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/workspace/mobile/reader_info_sheet.dart';

/// 阅读操作与钉住直接停靠在浮动工具栏，辅助动作收进菜单。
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedButtonSize = buttonSize ?? (compact ? 44.0 : 48.0);
    final gap = compact ? 2.0 : 4.0;
    final hasLeading = leadingActions != null;
    // 移动端顶栏第一行已常驻醒目的设置入口；底栏承接外部源操作时不再重复占一颗设置钮，
    // 设置入口同步收进底栏「更多」菜单，保证整条底栏紧凑且零冗余。
    final showInlineSettings = !(hasLeading && compact);

    Widget action(
      Glyph glyph,
      String label,
      VoidCallback? callback, {
      bool prominent = false,
      bool active = false,
    }) => ActionBubbleTarget(
      enabled: callback != null,
      child: ExpressiveIconButton(
        glyph: glyph,
        tooltip: label,
        onPressed: callback,
        size: resolvedButtonSize,
        active: active,
        activeTurns: 0,
        shape: prominent
            ? ExpressiveButtonShape.cookie4Sided
            : ExpressiveButtonShape.circle,
      ),
    );
    final trailingItems = <Widget>[
      if (!hideChapterControls) ...[
        action(
          AppGlyphs.skipPrevious,
          t.reader.previousChapter,
          previousChapter,
        ),
        action(AppGlyphs.layoutList, t.reader.selectChapter, selectChapter),
      ],
      if (showInlineSettings)
        action(
          AppGlyphs.sliders,
          t.reader.settings,
          openSettings,
          prominent: true,
        ),
      if (!hideChapterControls)
        action(AppGlyphs.skipNext, t.reader.nextChapter, nextChapter),
      action(
        AppGlyphs.pin,
        pinned ? t.reader.unpinBottomBar : t.reader.pinBottomBar,
        togglePinned,
        active: pinned,
      ),
      CommonPopupBox<void>(
        targetBuilder: (open) =>
            action(AppGlyphs.more, t.common.more, () => open()),
        popupBuilder: (context) => CommonPopupMenu(
          items: [
            if (!showInlineSettings)
              CommonPopupMenuItem(
                glyph: AppGlyphs.sliders,
                label: t.reader.settings,
                onPressed: openSettings,
              ),
            CommonPopupMenuItem(
              glyph: AppGlyphs.photos,
              label: thumbnailsVisible
                  ? t.reader.thumbnailStripCollapse
                  : t.reader.thumbnailStripExpand,
              checked: thumbnailsVisible,
              onPressed: toggleThumbnails,
            ),
            // 移动端上下文信息面板：五张信息卡盖在阅读器上，
            // 不用退出阅读去工作台找（桌面走右泳道的信息面板）。
            CommonPopupMenuItem(
              glyph: AppGlyphs.info,
              label: t.workspace.infoSheetEntry,
              onPressed: () => showReaderInfoBottomSheet(context),
            ),
            CommonPopupMenuItem(
              glyph: AppGlyphs.home,
              label: t.reader.backToHome,
              onPressed: goHome,
            ),
          ],
        ),
      ),
    ];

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
                for (var i = 0; i < trailingItems.length; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  trailingItems[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
