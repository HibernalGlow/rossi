import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/rossi_flutter_material_bridge.dart';
import 'package:zephyr/page/setting/common/rossi_settings_control_stage.dart';
import 'package:zephyr/page/setting/common/rossi_settings_bento_home.dart';
import 'package:zephyr/page/setting/common/rossi_settings_ui_controller.dart';
import 'package:zephyr/page/setting/common/setting_browser.dart';
import 'package:zephyr/page/setting/common/setting_detail_scope.dart';
import 'package:zephyr/page/setting/common/setting_scroll_spy.dart';
import 'package:zephyr/widgets/motion/retained_panel_switcher.dart';

/// Rossi 最新版设置主从浏览器（对齐 Ptilo `PtiloSettingsView`）：
/// - 桌面 / 平板：可收起 Bento 视觉侧栏（316/372dp）↔ 76dp `VenireSidebar` 图标轨（支持排序自定义）；
/// - 全局设置搜索采用 `VenireSettingSearchBar` + `VenireSettingSearchResultsList`；
/// - 右侧详情区开启 `SettingDetailScope(isModernStage: true)`，自动升级为最新连线 + 画布舞台；
/// - 与 Ptilo 唯一不同：顶栏与收起轨均常驻一键「经典 UI」按钮，随时无损切回老版设置 UI 并共存。
class RossiSettingsModernBrowser extends StatefulWidget {
  const RossiSettingsModernBrowser({
    super.key,
    required this.groups,
    required this.summary,
    this.showBackButton = false,
    this.onBack,
  });

  final List<SettingDestinationGroup> groups;
  final String summary;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  State<RossiSettingsModernBrowser> createState() =>
      _RossiSettingsModernBrowserState();
}

class _RossiSettingsModernBrowserState
    extends State<RossiSettingsModernBrowser> {
  final TextEditingController _searchController = TextEditingController();
  final SettingDetailBridge _detailBridge = SettingDetailBridge();
  final Set<String> _visited = <String>{};

  String? _selectedId;
  String _searchQuery = '';
  bool _showDetailOnCompact = false;

  @override
  void dispose() {
    _searchController.dispose();
    _detailBridge.dispose();
    super.dispose();
  }

  List<SettingDestination> get _allEntries =>
      widget.groups.expand((g) => g.entries).toList(growable: false);

  List<SettingDestination> _orderedRailEntries(
    List<SettingDestination> entries,
  ) {
    final savedOrder = RossiSettingsUiController.instance.sidebarOrder;
    if (savedOrder.isEmpty) return entries;
    final byId = {for (final e in entries) e.id: e};
    final ordered = <SettingDestination>[];
    final seen = <String>{};
    for (final id in savedOrder) {
      final entry = byId[id];
      if (entry != null && seen.add(id)) {
        ordered.add(entry);
      }
    }
    for (final entry in entries) {
      if (seen.add(entry.id)) {
        ordered.add(entry);
      }
    }
    return ordered;
  }

  void _selectDestination(
    SettingDestination entry, {
    required bool isCompact,
  }) {
    HapticFeedback.lightImpact();
    if (entry.detailBuilder == null) {
      entry.onOpen();
      return;
    }
    setState(() {
      _selectedId = entry.id;
      _visited.add(entry.id);
      if (isCompact) {
        _showDetailOnCompact = true;
      }
    });
  }

  List<VenireSettingSearchHit<SettingDestination>> _searchHits(String rawQuery) {
    final normalized = rawQuery.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    final hits = <VenireSettingSearchHit<SettingDestination>>[];
    for (final group in widget.groups) {
      for (final entry in group.entries) {
        final runtimeSections =
            _detailBridge.sectionsNotifier(entry.id).value.isNotEmpty
            ? _detailBridge.sectionsNotifier(entry.id).value
            : entry.sections;

        final directMatch = '${group.title} ${entry.title} ${entry.subtitle}'
            .toLowerCase()
            .contains(normalized);
        if (directMatch) {
          final iconData = RossiSettingsAutoStageExtractor.iconForGlyph(
            entry.icon,
          );
          hits.add(
            VenireSettingSearchHit<SettingDestination>(
              categoryId: entry,
              categoryTitle: entry.title,
              categoryIcon: iconData,
              title: entry.title,
              description: entry.subtitle.isNotEmpty
                  ? entry.subtitle
                  : group.title,
              score: 100,
            ),
          );
        }
        for (final section in runtimeSections) {
          if (section.matchesQuery(normalized)) {
            final kw = section.matchedKeyword(normalized);
            final iconData = RossiSettingsAutoStageExtractor.iconForGlyph(
              section.icon ?? entry.icon,
            );
            hits.add(
              VenireSettingSearchHit<SettingDestination>(
                categoryId: entry,
                categoryTitle: entry.title,
                categoryIcon: iconData,
                sectionId: section.id,
                title: section.title,
                description: kw != null && kw.isNotEmpty
                    ? '${entry.title} · $kw'
                    : entry.title,
                score: 80,
              ),
            );
          }
        }
      }
    }
    return hits;
  }

  void _openSearchHit(
    VenireSettingSearchHit<SettingDestination> hit, {
    required bool isCompact,
  }) {
    _selectDestination(hit.categoryId, isCompact: isCompact);
    if (hit.sectionId != null && hit.sectionId!.isNotEmpty) {
      requestSettingSectionJump(
        pageId: hit.categoryId.id,
        sectionId: hit.sectionId!,
      );
      requestVenireSettingSectionJump(
        pageId: hit.categoryId.id,
        sectionId: hit.sectionId!,
      );
    }
  }

  Future<void> _customizeSidebar(
    BuildContext context,
    List<SettingDestination> entries,
  ) {
    final isEn = LocaleSettings.currentLocale.languageCode == 'en';
    final ordered = _orderedRailEntries(entries);
    return showVenireNavigationCustomizationDialog(
      context,
      dialogKey: const ValueKey('rossi_settings_sidebar_order_dialog'),
      availableEntries: [
        for (final entry in entries)
          VenireNavigationEntrySpec(
            id: entry.id,
            label: entry.title,
            icon: GlyphIcon(entry.icon),
          ),
      ],
      desktop: VenireNavigationLayoutDraft(
        main: [for (final entry in ordered) entry.id],
        actions: const [],
      ),
      defaultDesktop: VenireNavigationLayoutDraft(
        main: [for (final entry in entries) entry.id],
        actions: const [],
      ),
      minMainPages: entries.length,
      showActionsSection: false,
      labels: VenireNavigationCustomizationLabels(
        title: isEn ? 'Settings Sidebar Order' : '设置侧栏排序',
        hint: isEn
            ? 'Drag items to customize the collapsed settings rail order.'
            : '拖拽条目调整收起态设置侧栏的展示顺序。',
        desktopTab: isEn ? 'Desktop' : '桌面',
        mobileTab: isEn ? 'Mobile' : '移动',
        mainSection: t.settings.globalTitle,
        actionsSection: isEn ? 'Actions' : '操作',
        actionsHint: '',
        available: isEn ? 'Available' : '可用项',
        actionTag: isEn ? 'Action' : '动作',
        moveToActions: isEn ? 'Move to actions' : '移到操作区',
        moveToMain: isEn ? 'Move to main' : '移到主列表',
        hide: isEn ? 'Hide' : '隐藏',
        reset: isEn ? 'Reset' : '恢复默认',
        cancel: t.common.cancel,
        save: t.common.confirm,
        saveFailed: isEn ? 'Save failed' : '保存失败',
        done: isEn ? 'Done' : '完成',
      ),
      onSave: (desktop, _) async {
        RossiSettingsUiController.instance.setSidebarOrder(desktop.main);
        return true;
      },
    );
  }

  Widget _buildCollapsedRail(
    BuildContext context, {
    required List<SettingDestination> entries,
    required SettingDestination? selected,
  }) {
    final isEn = LocaleSettings.currentLocale.languageCode == 'en';
    final ordered = _orderedRailEntries(entries);
    final selectedIdx = selected == null
        ? 0
        : ordered.indexWhere((e) => e.id == selected.id).clamp(0, ordered.length - 1);

    return VenireSidebar(
      key: const ValueKey('rossi_settings_collapsed_rail'),
      destinations: [
        for (final entry in ordered)
          VenireSidebarDestination(
            id: entry.id,
            label: entry.title,
            icon: GlyphIcon(entry.icon, size: 20),
            tooltip: entry.title,
          ),
      ],
      selectedIndex: selectedIdx,
      expanded: false,
      compactWidth: 76,
      expandedWidth: 372,
      toggleKey: const ValueKey('rossi_settings_bento_toggle'),
      togglePlacement: VenireSidebarTogglePlacement.top,
      toggleExpandLabel: isEn ? 'Expand' : '展开',
      toggleCollapseLabel: isEn ? 'Collapse' : '收起',
      toggleTooltip: isEn ? 'Expand sidebar' : '展开设置侧栏',
      onToggle: RossiSettingsUiController.instance.toggleSidebarCollapsed,
      onCustomize: () => _customizeSidebar(context, entries),
      customizeLabel: isEn ? 'Customize order' : '自定义侧栏排序',
      reduceMotion:
          eInkInstantRoutes || MediaQuery.disableAnimationsOf(context),
      actions: [
        VenireSidebarAction(
          id: 'rossi_switch_legacy_ui',
          label: isEn ? 'Classic UI' : '经典 UI',
          tooltip: isEn ? 'Switch to Classic Settings UI' : '一键切回老版经典设置 UI',
          icon: const Icon(Icons.history_rounded, size: 20),
          onTap: () =>
              RossiSettingsUiController.instance.setUseLegacySettingsUi(true),
        ),
      ],
      onSelected: (index) =>
          _selectDestination(ordered[index], isCompact: false),
    );
  }

  Widget _buildCategoryPane(
    BuildContext context, {
    required bool isCompact,
    required String? selectedId,
  }) {
    final isEn = LocaleSettings.currentLocale.languageCode == 'en';
    final theme = Theme.of(context);
    final hits = _searchHits(_searchQuery);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                if (widget.showBackButton && widget.onBack != null) ...[
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    t.settings.globalTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Tooltip(
                  message: isEn
                      ? 'Switch back to Classic Settings UI'
                      : '一键回退到老版经典设置 UI',
                  child: TextButton.icon(
                    key: const ValueKey('rossi_settings_legacy_toggle'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    onPressed: () => RossiSettingsUiController.instance
                        .setUseLegacySettingsUi(true),
                    icon: const Icon(Icons.history_rounded, size: 17),
                    label: Text(isEn ? 'Classic' : '经典 UI'),
                  ),
                ),
                if (!isCompact)
                  IconButton(
                    key: const ValueKey('rossi_settings_bento_toggle'),
                    tooltip: isEn ? 'Collapse sidebar' : '收起侧栏',
                    onPressed:
                        RossiSettingsUiController.instance.toggleSidebarCollapsed,
                    icon: const Icon(Icons.menu_open_rounded, size: 20),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: VenireSettingSearchBar(
              searchKey: const ValueKey('rossi_settings_search_input'),
              controller: _searchController,
              query: _searchQuery,
              hintText: t.settings.searchCategories,
              clearTooltip: t.common.clear,
              onChanged: (v) => setState(() => _searchQuery = v),
              onSubmitted: (_) {
                if (hits.isNotEmpty) {
                  _openSearchHit(hits.first, isCompact: isCompact);
                }
              },
            ),
          ),
          Expanded(
            child: _searchQuery.trim().isNotEmpty
                ? VenireSettingSearchResultsList<SettingDestination>(
                    listKey: const ValueKey('rossi_settings_search_results'),
                    hits: hits,
                    emptyText: t.settings.noMatchingCategories,
                    itemKeyBuilder: (hit, idx) => ValueKey(
                      'rossi_settings_search_hit_${hit.categoryId.id}_$idx',
                    ),
                    onSelectHit: (hit) =>
                        _openSearchHit(hit, isCompact: isCompact),
                  )
                : RossiSettingsBentoHome(
                    groups: widget.groups,
                    selectedId: selectedId,
                    showSelectionHighlight: !isCompact,
                    onSelectDestination: (entry) =>
                        _selectDestination(entry, isCompact: isCompact),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailPane(
    BuildContext context, {
    required List<SettingDestination> details,
    required SettingDestination selected,
    required VoidCallback? onCompactBack,
  }) {
    _visited.add(selected.id);
    final scheme = Theme.of(context).colorScheme;
    final detailSwitcher = RetainedPanelSwitcher(
      selectedId: selected.id,
      axis: Axis.vertical,
      children: {
        for (final entry in details)
          if (_visited.contains(entry.id))
            entry.id: SettingDetailScope(
              pageId: entry.id,
              declaredSections: entry.sections,
              bridge: _detailBridge,
              isModernStage: true,
              onCompactBack: onCompactBack,
              child: Builder(
                builder: (detailContext) => entry.detailBuilder!(detailContext),
              ),
            ),
      },
    );

    return Material(
      key: ValueKey('rossi_modern_detail_${selected.id}'),
      color: scheme.surface,
      child: detailSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _allEntries;
    final details = entries
        .where((entry) => entry.detailBuilder != null)
        .toList(growable: false);
    final selected =
        details.where((entry) => entry.id == _selectedId).firstOrNull ??
        details.firstOrNull;
    final scheme = Theme.of(context).colorScheme;

    return RossiFlutterMaterialBridge(
      child: ListenableBuilder(
        listenable: RossiSettingsUiController.instance,
        builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isCompact = width < 640 || selected == null;
            final isTablet = !isCompact && width < 1080;

            if (isCompact) {
              return PopScope(
                canPop: !_showDetailOnCompact,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop && _showDetailOnCompact) {
                    setState(() => _showDetailOnCompact = false);
                  }
                },
                child: Material(
                  key: const ValueKey('rossi_modern_settings_screen'),
                  color: _showDetailOnCompact
                      ? scheme.surface
                      : scheme.surfaceContainerLow,
                  child: _showDetailOnCompact && selected != null
                      ? _buildDetailPane(
                          context,
                          details: details,
                          selected: selected,
                          onCompactBack: () =>
                              setState(() => _showDetailOnCompact = false),
                        )
                      : _buildCategoryPane(
                          context,
                          isCompact: true,
                          selectedId: selected?.id,
                        ),
                ),
              );
            }

            final collapsed =
                RossiSettingsUiController.instance.sidebarCollapsed;
            final reduceMotion =
                eInkInstantRoutes || MediaQuery.disableAnimationsOf(context);

            return Material(
              key: const ValueKey('rossi_modern_settings_screen'),
              color: scheme.surfaceContainerLow,
              child: Row(
                children: [
                  AnimatedContainer(
                    key: const ValueKey('rossi_settings_category_pane'),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    width: collapsed ? 76 : (isTablet ? 316 : 372),
                    child: Material(
                      color: scheme.surfaceContainerLow,
                      clipBehavior: Clip.hardEdge,
                      child: collapsed
                          ? _buildCollapsedRail(
                              context,
                              entries: entries,
                              selected: selected,
                            )
                          : OverflowBox(
                              minWidth: isTablet ? 316 : 372,
                              maxWidth: isTablet ? 316 : 372,
                              alignment: AlignmentDirectional.topStart,
                              child: _buildCategoryPane(
                                context,
                                isCompact: false,
                                selectedId: selected.id,
                              ),
                            ),
                    ),
                  ),
                  Expanded(
                    child: _buildDetailPane(
                      context,
                      details: details,
                      selected: selected,
                      onCompactBack: null,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      ),
    );
  }
}
