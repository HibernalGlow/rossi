import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonSize,
        VenireCustomizableActionGroup,
        VenireMoreMenuItem,
        VenireTopWorkspaceActionSpec,
        VenireTopWorkspaceCustomizerTab,
        VenireTopWorkspaceItemPlacement,
        showVenireTopWorkspaceCustomizer;

import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/expressive/expressive_icon_button.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/workspace/model/shelf_library_query.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_swimlane_kanban_dialog.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_editorial_canvas.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_presentation_button.dart';
import 'package:zephyr/workspace/widgets/library_view/library_view_mode.dart';
import 'package:zephyr/workspace/widgets/library_view/shelf_menu_button.dart';
import 'package:zephyr/widgets/search/search_history_field.dart';
import 'package:zephyr/widgets/search/search_history_store.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 书签 / 历史 / 离线漫画共享工具栏：接入 Venire 顶部工作区自定义体系。
///
/// 支持视图模式、编辑部展示、排序、时间线、搜索、导入导出等动作的自由排序与
/// 「显示 / 更多 / 隐藏」分流，并支持按 [historyScope] 独立持久化。
class ShelfListToolbar extends StatefulWidget {
  ShelfListToolbar({
    super.key,
    required this.viewMode,
    required this.onViewMode,
    required this.sort,
    required this.onSort,
    required this.searchController,
    required this.onKeywordChanged,
    required this.count,
    this.onExport,
    this.presentationButton,
    this.onImport,
    this.portLabel,
    this.timelineOn = false,
    this.onTimeline,
    this.busy = false,
    this.historyScope = 'library-filter',
    String? searchHint,
  }) : searchHint = searchHint ?? t.workspace.searchTitleAuthorSource;

  final Widget? presentationButton;
  final LibraryViewMode viewMode;
  final ValueChanged<LibraryViewMode> onViewMode;
  final ShelfSort sort;
  final ValueChanged<ShelfSort> onSort;
  final TextEditingController searchController;
  final ValueChanged<String> onKeywordChanged;

  /// 当前列表的条目数。
  final int count;

  /// 导出与导入。两者都不给时整组不出现。
  final VoidCallback? onExport;
  final VoidCallback? onImport;

  /// 时间线是否开着。开了之后视图档与排序这两颗键会灰掉。
  final bool timelineOn;

  /// 时间线的切换动作。不给则这一侧没有时间线。
  final VoidCallback? onTimeline;

  /// 这一组的名字，出现在触发键的 tooltip 上（「书签数据」/「历史数据」）。
  final String? portLabel;

  /// 有请求在飞（正在读写文件）：整组禁用，避免叠动作。
  final bool busy;
  final String searchHint;
  final String historyScope;

  @override
  State<ShelfListToolbar> createState() => _ShelfListToolbarState();
}

class _ShelfListToolbarState extends State<ShelfListToolbar> {
  bool _searchExpanded = false;
  late String _lastSearchText;

  RossiTopWorkspaceConfigStore get _store =>
      RossiTopWorkspaceConfigStore.forSurface(
        'shelf_toolbar_${widget.historyScope}',
      );

  @override
  void initState() {
    super.initState();
    _lastSearchText = widget.searchController.text;
    _searchExpanded = _lastSearchText.isNotEmpty;
    widget.searchController.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant ShelfListToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchController != widget.searchController) {
      oldWidget.searchController.removeListener(_onTextChanged);
      widget.searchController.addListener(_onTextChanged);
      _lastSearchText = widget.searchController.text;
      _searchExpanded = _lastSearchText.isNotEmpty;
    }
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.searchController.text;
    if (text == _lastSearchText) return;
    final wasNotEmpty = _lastSearchText.isNotEmpty;
    _lastSearchText = text;
    if (wasNotEmpty && text.isEmpty && mounted) {
      setState(() => _searchExpanded = false);
    }
  }

  bool get _hasPort => widget.onExport != null || widget.onImport != null;

  String get _surfaceTitle => switch (widget.historyScope) {
    'bookmarks' => t.workspace.bookmarks,
    'reading-history' => t.workspace.readingHistory,
    'download-offline' => t.download.offlineTitle,
    _ => widget.portLabel ?? '列表工具栏',
  };

  List<VenireTopWorkspaceActionSpec> _buildActionSpecs(
    BuildContext context,
    bool searchOn,
  ) {
    final mode = widget.viewMode;
    return <VenireTopWorkspaceActionSpec>[
      VenireTopWorkspaceActionSpec(
        id: 'view-mode',
        label: '视图模式：${mode.label}',
        tooltip: widget.timelineOn
            ? t.workspace.viewModeNotInTimeline
            : '视图模式：${mode.label}',
        icon: GlyphIcon(mode.icon, size: 17),
        selected: !widget.timelineOn,
        enabled: !widget.timelineOn,
        contentBuilder: (context, previewOnly) => previewOnly
            ? IconButton(
                tooltip: '视图模式：${mode.label}',
                onPressed: null,
                icon: GlyphIcon(mode.icon, size: 17),
              )
            : ShelfMenuButton(
                tooltip: widget.timelineOn
                    ? t.workspace.viewModeNotInTimeline
                    : '视图模式：${mode.label}',
                glyph: mode.icon,
                shape: ExpressiveButtonShape.gem,
                enabled: !widget.timelineOn,
                menuChildren: [
                  for (final option in LibraryViewMode.values)
                    ShelfMenuItem(
                      label: option.label,
                      glyph: option.icon,
                      selected: option == mode,
                      onPressed: () => widget.onViewMode(option),
                    ),
                ],
              ),
        overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
          label: '视图模式：${mode.label}',
          leading: GlyphIcon(mode.icon, size: 17),
          subItems: [
            for (final option in LibraryViewMode.values)
              VenireMoreMenuItem(
                label: option.label,
                leading: GlyphIcon(option.icon, size: 17),
                checked: option == mode,
                onPressed: widget.timelineOn
                    ? null
                    : (previewOnly ? () {} : () => widget.onViewMode(option)),
              ),
          ],
        ),
      ),
      if (widget.presentationButton != null)
        VenireTopWorkspaceActionSpec(
          id: 'presentation',
          label: t.workspace.displayWallCustom,
          tooltip: LibraryPresentationButton.tooltip,
          icon: const GlyphIcon(AppGlyphs.gradient, size: 17),
          onPressed: () => _openCustomizer(
            context,
            searchOn,
            initialExtraTabId:
                LibraryEditorialCanvasState.displayWallCustomizerTabId,
          ),
          contentBuilder: (context, previewOnly) {
            if (previewOnly) {
              return IconButton(
                tooltip: LibraryPresentationButton.tooltip,
                onPressed: null,
                icon: const GlyphIcon(AppGlyphs.gradient, size: 17),
              );
            }
            final btn = widget.presentationButton!;
            if (btn is LibraryPresentationButton) {
              return LibraryPresentationButton(
                canvasKey: btn.canvasKey,
                enabled: btn.enabled,
                onOpenSettings: () => _openCustomizer(
                  context,
                  searchOn,
                  initialExtraTabId:
                      LibraryEditorialCanvasState.displayWallCustomizerTabId,
                ),
              );
            }
            return btn;
          },
        ),
      VenireTopWorkspaceActionSpec(
        id: 'sort',
        label:
            '排序：${widget.sort.field.label} · '
            '${widget.sort.ascending ? '升序' : '降序'}',
        tooltip: widget.timelineOn
            ? t.workspace.sortingTimelineFixed
            : '排序：${widget.sort.field.label} · '
                  '${widget.sort.ascending ? '升序' : '降序'}',
        icon: const GlyphIcon(AppGlyphs.sort, size: 17),
        selected: !widget.timelineOn,
        enabled: !widget.timelineOn,
        contentBuilder: (context, previewOnly) => previewOnly
            ? const IconButton(
                tooltip: '排序',
                onPressed: null,
                icon: GlyphIcon(AppGlyphs.sort, size: 17),
              )
            : ShelfMenuButton(
                tooltip: widget.timelineOn
                    ? t.workspace.sortingTimelineFixed
                    : '排序：${widget.sort.field.label} · '
                          '${widget.sort.ascending ? '升序' : '降序'}',
                glyph: AppGlyphs.sort,
                shape: ExpressiveButtonShape.fan,
                enabled: !widget.timelineOn,
                menuChildren: [
                  for (final field in ShelfSortField.values)
                    ShelfMenuItem(
                      label: field.label,
                      selected: field == widget.sort.field,
                      onPressed: () =>
                          widget.onSort(widget.sort.toggled(field)),
                    ),
                  const ShelfMenuDivider(),
                  ShelfMenuItem(
                    label: widget.sort.ascending
                        ? t.workspace.switchDescending
                        : t.workspace.switchAscending,
                    glyph: widget.sort.ascending
                        ? AppGlyphs.arrowDown
                        : AppGlyphs.arrowUp,
                    onPressed: () => widget.onSort(
                      ShelfSort(
                        field: widget.sort.field,
                        ascending: !widget.sort.ascending,
                      ),
                    ),
                  ),
                ],
              ),
        overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
          label: '排序：${widget.sort.field.label}',
          leading: const GlyphIcon(AppGlyphs.sort, size: 17),
          subItems: [
            for (final field in ShelfSortField.values)
              VenireMoreMenuItem(
                label: field.label,
                checked: field == widget.sort.field,
                onPressed: widget.timelineOn
                    ? null
                    : (previewOnly
                          ? () {}
                          : () => widget.onSort(widget.sort.toggled(field))),
              ),
            VenireMoreMenuItem(
              label: widget.sort.ascending
                  ? t.workspace.switchDescending
                  : t.workspace.switchAscending,
              leading: GlyphIcon(
                widget.sort.ascending ? AppGlyphs.arrowDown : AppGlyphs.arrowUp,
                size: 17,
              ),
              dividerBefore: true,
              onPressed: widget.timelineOn
                  ? null
                  : (previewOnly
                        ? () {}
                        : () => widget.onSort(
                            ShelfSort(
                              field: widget.sort.field,
                              ascending: !widget.sort.ascending,
                            ),
                          )),
            ),
          ],
        ),
      ),
      if (widget.onTimeline != null)
        VenireTopWorkspaceActionSpec(
          id: 'timeline',
          label: widget.timelineOn
              ? t.workspace.exitTimeline
              : t.workspace.timelineByDay,
          tooltip: widget.timelineOn
              ? t.workspace.exitTimeline
              : t.workspace.timelineByDay,
          icon: const GlyphIcon(AppGlyphs.clock, size: 17),
          selected: widget.timelineOn,
          onPressed: widget.onTimeline,
        ),
      VenireTopWorkspaceActionSpec(
        id: 'search',
        label: _searchExpanded ? t.workspace.collapseSearch : '搜索',
        tooltip: _searchExpanded ? t.workspace.collapseSearch : '搜索',
        icon: const GlyphIcon(AppGlyphs.search, size: 17),
        selected: searchOn,
        onPressed: () => setState(() => _searchExpanded = !_searchExpanded),
      ),
      if (_hasPort)
        VenireTopWorkspaceActionSpec(
          id: 'port',
          label: widget.portLabel ?? t.workspace.importExport,
          tooltip: widget.portLabel ?? t.workspace.importExport,
          icon: const GlyphIcon(AppGlyphs.export, size: 17),
          enabled: !widget.busy,
          defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
          contentBuilder: (context, previewOnly) => previewOnly
              ? IconButton(
                  tooltip: widget.portLabel ?? t.workspace.importExport,
                  onPressed: null,
                  icon: const GlyphIcon(AppGlyphs.export, size: 17),
                )
              : ShelfMenuButton(
                  tooltip: widget.portLabel ?? t.workspace.importExport,
                  glyph: AppGlyphs.export,
                  enabled: !widget.busy,
                  menuChildren: [
                    ShelfMenuItem(
                      label: t.workspace.exportAsJson,
                      glyph: AppGlyphs.cloudDownload,
                      onPressed: widget.busy ? null : widget.onExport,
                    ),
                    ShelfMenuItem(
                      label: t.workspace.importFromJson,
                      glyph: AppGlyphs.upload,
                      onPressed: widget.busy ? null : widget.onImport,
                    ),
                  ],
                ),
          overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
            label: widget.portLabel ?? t.workspace.importExport,
            leading: const GlyphIcon(AppGlyphs.export, size: 17),
            subItems: [
              if (widget.onExport != null)
                VenireMoreMenuItem(
                  label: t.workspace.exportAsJson,
                  leading: const GlyphIcon(AppGlyphs.cloudDownload, size: 17),
                  onPressed: widget.busy
                      ? null
                      : (previewOnly ? () {} : widget.onExport),
                ),
              if (widget.onImport != null)
                VenireMoreMenuItem(
                  label: t.workspace.importFromJson,
                  leading: const GlyphIcon(AppGlyphs.upload, size: 17),
                  onPressed: widget.busy
                      ? null
                      : (previewOnly ? () {} : widget.onImport),
                ),
            ],
          ),
        ),
    ];
  }

  LibraryEditorialCanvasState? get _wallCanvasState {
    final btn = widget.presentationButton;
    if (btn is LibraryPresentationButton) {
      return btn.canvasKey.currentState;
    }
    return null;
  }

  Future<void> _openCustomizer(
    BuildContext context,
    bool searchOn, {
    String? initialExtraTabId,
  }) async {
    final wallTab = _wallCanvasState?.buildCustomizerTab();
    final result = await showVenireTopWorkspaceCustomizer<void>(
      context,
      title: _surfaceTitle,
      initialConfig: _store.config,
      actionSpecs: _buildActionSpecs(context, searchOn),
      searchHint: widget.searchHint,
      supportsInlineSearch: true,
      extraTabs: <VenireTopWorkspaceCustomizerTab>[?wallTab],
      initialExtraTabId: initialExtraTabId,
    );
    if (result != null && mounted) {
      await _store.update(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = _store;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final surfaceConfig = store.config;
        final showSearch =
            _searchExpanded ||
            surfaceConfig.showInlineSearch ||
            widget.searchController.text.isNotEmpty;
        final specs = _buildActionSpecs(context, showSearch);

        return ActionBubbleRegion(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onLongPress: () => _openCustomizer(context, showSearch),
                onSecondaryTap: () => _openCustomizer(context, showSearch),
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        VenireCustomizableActionGroup(
                          specs: specs,
                          rules: surfaceConfig.actions,
                          displayMode: surfaceConfig.actionDisplayMode,
                          onOpenCustomize: () =>
                              _openCustomizer(context, showSearch),
                          customizeActionLabel: '自定义工具栏',
                          overflowTooltip: t.common.more,
                          height: 40,
                          size: ConnectedButtonSize.s,
                          spacing: 4,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${widget.count} 项',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ExpressiveReveal(
                visible: showSearch,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _buildSearchField(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 搜索独立向下展开；填充圆角容器承接焦点，不画移动椭圆。
  Widget _buildSearchField(BuildContext context) {
    return SearchHistoryField(
      history: SearchHistoryStore.local(widget.historyScope),
      controller: widget.searchController,
      autofocus: !_store.config.showInlineSearch,
      style: Theme.of(context).textTheme.bodySmall,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.searchHint,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        prefixIcon: const GlyphIcon(AppGlyphs.search),
        suffixIcon: IconButton(
          tooltip: t.workspace.clearSearchAndCollapse,
          icon: const GlyphIcon(AppGlyphs.close),
          onPressed: () {
            widget.searchController.clear();
            widget.onKeywordChanged('');
            setState(() => _searchExpanded = false);
          },
        ),
      ),
      onChanged: widget.onKeywordChanged,
    );
  }
}
