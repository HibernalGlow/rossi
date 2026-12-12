import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonOption,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        VenireTopWorkspaceActionRuleEditor,
        VenireTopWorkspaceActionSpec,
        VenireTopWorkspaceItemPlacement,
        VenireTopWorkspaceItemRule;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/model/reader_toolbar_customization.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';

/// 阅读器工具栏自定义分区（共用 Venire 共享多视图规则编辑器内核，Rossi & Ptilo 统一体验）：
/// - 顶栏 / 底栏分组切换；
/// - 随时切换 5 种交互视图（标签池 / 三列看板 / 预览舞台 / 单轨闸门 / 经典列表）与一键预设；
/// - 支持一键控制外部源（Ptilo）快捷操作岛显隐与恢复默认。
class ReaderToolbarCustomizationSection extends StatefulWidget {
  const ReaderToolbarCustomizationSection({super.key});

  @override
  State<ReaderToolbarCustomizationSection> createState() =>
      _ReaderToolbarCustomizationSectionState();
}

class _ReaderToolbarCustomizationSectionState
    extends State<ReaderToolbarCustomizationSection> {
  bool _editingBottomBar = false;

  static VenireTopWorkspaceItemPlacement _toVenirePlacement(
    ReaderToolbarItemPlacement p,
  ) => switch (p) {
    ReaderToolbarItemPlacement.visible =>
      VenireTopWorkspaceItemPlacement.visible,
    ReaderToolbarItemPlacement.overflow =>
      VenireTopWorkspaceItemPlacement.overflow,
    ReaderToolbarItemPlacement.hidden => VenireTopWorkspaceItemPlacement.hidden,
  };

  static ReaderToolbarItemPlacement _fromVenirePlacement(
    VenireTopWorkspaceItemPlacement p,
  ) => switch (p) {
    VenireTopWorkspaceItemPlacement.visible =>
      ReaderToolbarItemPlacement.visible,
    VenireTopWorkspaceItemPlacement.overflow =>
      ReaderToolbarItemPlacement.overflow,
    VenireTopWorkspaceItemPlacement.hidden => ReaderToolbarItemPlacement.hidden,
  };

  static Glyph _glyphForAction(String id, {required bool isBottomBar}) {
    if (isBottomBar) {
      return switch (id) {
        ReaderBottomBarActionIds.prevChapter => AppGlyphs.skipPrevious,
        ReaderBottomBarActionIds.chapterList => AppGlyphs.layoutList,
        ReaderBottomBarActionIds.settings => AppGlyphs.sliders,
        ReaderBottomBarActionIds.nextChapter => AppGlyphs.skipNext,
        ReaderBottomBarActionIds.thumbnails => AppGlyphs.photos,
        ReaderBottomBarActionIds.pinBottomBar => AppGlyphs.pin,
        ReaderBottomBarActionIds.goHome => AppGlyphs.home,
        _ => AppGlyphs.apps,
      };
    }
    return switch (id) {
      ReaderTopBarActionIds.readingMode => AppGlyphs.panorama,
      ReaderTopBarActionIds.upscale => AppGlyphs.sparkle,
      ReaderTopBarActionIds.translate => AppGlyphs.translate,
      ReaderTopBarActionIds.zoom => AppGlyphs.zoomIn,
      ReaderTopBarActionIds.rotate => AppGlyphs.rotateRight,
      ReaderTopBarActionIds.layout => AppGlyphs.gridPlus,
      ReaderTopBarActionIds.download => AppGlyphs.download,
      ReaderTopBarActionIds.fullscreen => AppGlyphs.fullscreen,
      ReaderTopBarActionIds.pinTopBar => AppGlyphs.pin,
      _ => AppGlyphs.apps,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ReaderToolbarCustomizationStore.instance,
      builder: (context, _) {
        final store = ReaderToolbarCustomizationStore.instance;
        final cfg = store.value;
        final rules = _editingBottomBar
            ? cfg.normalizedBottomBarItems
            : cfg.normalizedTopBarItems;
        final defaults = _editingBottomBar
            ? ReaderToolbarCustomization.defaultBottomBarItems
            : ReaderToolbarCustomization.defaultTopBarItems;
        final defaultPlacementById = {
          for (final d in defaults) d.id: _toVenirePlacement(d.placement),
        };

        void updateRules(List<VenireTopWorkspaceItemRule> next) {
          HapticFeedback.selectionClick();
          final converted = [
            for (final r in next)
              ReaderToolbarItemRule(
                id: r.id,
                placement: _fromVenirePlacement(r.placement),
              ),
          ];
          store.update(
            (c) => _editingBottomBar
                ? c.copyWith(bottomBarItems: converted)
                : c.copyWith(topBarItems: converted),
          );
        }

        return SettingsSection(
          title: '阅读器工具栏自定义',
          icon: AppGlyphs.gridPlus,
          trailing: TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              store.reset();
            },
            child: const Text('恢复默认'),
          ),
          children: [
            SettingsCardGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: ConnectedButtonGroup.singleSelect<bool>(
                    equalWidth: true,
                    size: ConnectedButtonSize.s,
                    height: 38,
                    style: ConnectedButtonStyle.tonal,
                    selected: _editingBottomBar,
                    options: const [
                      ConnectedButtonOption<bool>(
                        value: false,
                        icon: GlyphIcon(AppGlyphs.rowsTwo, size: 16),
                        label: Text('顶栏按钮'),
                      ),
                      ConnectedButtonOption<bool>(
                        value: true,
                        icon: GlyphIcon(AppGlyphs.layoutList, size: 16),
                        label: Text('底栏按钮'),
                      ),
                    ],
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _editingBottomBar = v);
                    },
                  ),
                ),
                SettingsSwitchTile(
                  title: '显示外部源操作岛（Ptilo）',
                  subtitle: '在顶栏或移动端底栏展示收藏、Keep、下载与标签快捷组',
                  value: cfg.showExternalSourceActions,
                  onChanged: (v) => store.update(
                    (c) => c.copyWith(showExternalSourceActions: v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: VenireTopWorkspaceActionRuleEditor(
                    specs: [
                      for (final r in rules)
                        VenireTopWorkspaceActionSpec(
                          id: r.id,
                          label: _editingBottomBar
                              ? ReaderBottomBarActionIds.labelOf(r.id)
                              : ReaderTopBarActionIds.labelOf(r.id),
                          icon: GlyphIcon(
                            _glyphForAction(
                              r.id,
                              isBottomBar: _editingBottomBar,
                            ),
                            size: 16,
                          ),
                          defaultPlacement:
                              defaultPlacementById[r.id] ??
                              VenireTopWorkspaceItemPlacement.visible,
                        ),
                    ],
                    rules: [
                      for (final r in rules)
                        VenireTopWorkspaceItemRule(
                          id: r.id,
                          placement: _toVenirePlacement(r.placement),
                        ),
                    ],
                    onRulesChanged: updateRules,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
