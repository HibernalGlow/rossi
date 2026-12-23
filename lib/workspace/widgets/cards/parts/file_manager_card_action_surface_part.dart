part of '../file_manager_card.dart';

extension _FileManagerCardActionSurfacePart on _FileManagerCardState {
  VenireTopWorkspaceConfig _actionConfig(BuildContext context) {
    final raw = context.select<GlobalSettingCubit, String>(
      (cubit) => cubit.state.fileManagerSetting.actionSurfaceJson,
    );
    return VenireTopWorkspaceConfig.tryParseJsonString(raw);
  }

  void _persistActionConfig(
    BuildContext context,
    VenireTopWorkspaceConfig config,
  ) {
    context.read<GlobalSettingCubit>().updateFileManagerSetting(
      (current) => current.copyWith(actionSurfaceJson: config.toJsonString()),
    );
  }

  Future<void> _openActionCustomizer(
    BuildContext context,
    FileManagerSnapshot snapshot,
    VenireTopWorkspaceConfig config, {
    String? initialExtraTabId,
  }) async {
    final wallTab = _canvasKey.currentState?.buildCustomizerTab();
    final result = await showVenireTopWorkspaceCustomizer<void>(
      context,
      title: t.settings.fileManagerCustomize,
      initialConfig: config,
      actionSpecs: _allFileManagerActionSpecs(context, snapshot),
      supportsInlineSearch: false,
      extraTabs: [if (wallTab != null) wallTab],
      initialExtraTabId: initialExtraTabId,
    );
    if (result != null && context.mounted) {
      _persistActionConfig(context, result);
    }
  }

  List<VenireTopWorkspaceActionSpec> _allFileManagerActionSpecs(
    BuildContext context,
    FileManagerSnapshot snapshot, {
    bool expandedNavigation = false,
  }) {
    final homeEnabled = context
        .read<GlobalSettingCubit>()
        .state
        .fileManagerSetting
        .homeEnabled;
    final activeTab = snapshot.tabs.firstWhere(
      (tab) => tab.id == snapshot.activeTabId,
    );
    final filters = <FileManagerEntryFilter, (String, Glyph)>{
      FileManagerEntryFilter.all: (t.common.all, AppGlyphs.apps),
      FileManagerEntryFilter.folders: (
        t.workspace.folderLabel,
        AppGlyphs.folder,
      ),
      FileManagerEntryFilter.archives: (
        t.workspace.archiveLabel,
        AppGlyphs.openBook,
      ),
      FileManagerEntryFilter.images: (
        t.workspace.imagesLabel,
        AppGlyphs.photos,
      ),
      FileManagerEntryFilter.video: (
        t.workspace.videoLabel,
        AppGlyphs.playCircle,
      ),
      FileManagerEntryFilter.audio: (t.workspace.audioLabel, AppGlyphs.music),
    };
    final fields = <FileManagerSortField, (String, Glyph)>{
      FileManagerSortField.name: (t.workspace.nameLabel, AppGlyphs.textShort),
      FileManagerSortField.type: (
        t.workspace.entryTypeLabel,
        AppGlyphs.category,
      ),
      FileManagerSortField.size: (t.workspace.sizeLabel, AppGlyphs.resize),
      FileManagerSortField.date: (t.workspace.modifiedDate, AppGlyphs.calendar),
      FileManagerSortField.random: (t.workspace.randomLabel, AppGlyphs.dice),
    };
    String depthLabel(int depth) =>
        depth == 32 ? t.workspace.maxThirtyTwoLevels : '$depth';

    VenireTopWorkspaceActionSpec action({
      required String id,
      required String label,
      required Glyph glyph,
      required Widget Function() build,
      required VoidCallback? onPressed,
      bool selected = false,
      bool enabled = true,
      VenireTopWorkspaceItemPlacement defaultPlacement =
          VenireTopWorkspaceItemPlacement.visible,
      List<VenireMoreMenuItem> overflowChoices = const [],
    }) => VenireTopWorkspaceActionSpec(
      id: id,
      label: label,
      tooltip: label,
      icon: GlyphIcon(glyph),
      selected: selected,
      enabled: enabled,
      onPressed: onPressed,
      contentBuilder: (context, previewOnly) => previewOnly
          ? IconButton(tooltip: label, onPressed: null, icon: GlyphIcon(glyph))
          : build(),
      defaultPlacement: defaultPlacement,
      overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
        label: label,
        leading: GlyphIcon(glyph),
        checked: selected ? true : null,
        onPressed: enabled && overflowChoices.isEmpty
            ? (previewOnly ? () {} : onPressed)
            : null,
        subItems: [
          for (final item in overflowChoices)
            VenireMoreMenuItem(
              key: item.key,
              label: item.label,
              icon: item.icon,
              leading: item.leading,
              subtitle: item.subtitle,
              detail: item.detail,
              onPressed: previewOnly ? () {} : item.onPressed,
              danger: item.danger,
              checked: item.checked,
              dividerBefore: item.dividerBefore,
              sectionTitle: item.sectionTitle,
            ),
        ],
      ),
    );

    Widget popup({
      required String tooltip,
      required Glyph glyph,
      required List<CommonPopupMenuItem> items,
    }) => CommonPopupBox(
      targetBuilder: (open) => IconButton(
        tooltip: tooltip,
        onPressed: !_busy ? open : null,
        style: FileManagerToolbarIconButton.materialUiStyle(context),
        icon: GlyphIcon(glyph),
      ),
      popupBuilder: (_) => CommonPopupMenu(items: items),
    );

    VenireTopWorkspaceActionSpec toggleAction({
      required String id,
      required String label,
      required Glyph glyph,
      required bool selected,
      required VoidCallback onPressed,
      VenireTopWorkspaceItemPlacement defaultPlacement =
          VenireTopWorkspaceItemPlacement.visible,
    }) => action(
      id: id,
      label: label,
      glyph: glyph,
      selected: selected,
      enabled: !_busy,
      defaultPlacement: defaultPlacement,
      onPressed: onPressed,
      build: () => FileManagerToolbarToggleButton(
        glyph: glyph,
        tooltip: label,
        on: selected,
        enabled: !_busy,
        onPressed: onPressed,
      ),
    );

    final navigationSpec = action(
      id: 'navigation',
      label: t.settings.operationBindingCategoryNavigation,
      glyph: AppGlyphs.arrowBack,
      selected: false,
      enabled: !_busy,
      defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
      onPressed: null,
      overflowChoices: [
        VenireMoreMenuItem(
          label: t.workspace.back,
          leading: const GlyphIcon(AppGlyphs.chevronBack),
          onPressed: !_busy && activeTab.canGoBack
              ? () => _apply((id) => fileManagerGoBack(id: id))
              : null,
        ),
        VenireMoreMenuItem(
          label: t.workspace.forward,
          leading: const GlyphIcon(AppGlyphs.chevronForward),
          onPressed: !_busy && activeTab.canGoForward
              ? () => _apply((id) => fileManagerGoForward(id: id))
              : null,
        ),
        VenireMoreMenuItem(
          label: t.workspace.parentDirectory,
          leading: const GlyphIcon(AppGlyphs.chevronUp),
          onPressed: !_busy && snapshot.canGoUp
              ? () => _apply((id) => fileManagerGoUp(id: id))
              : null,
        ),
        VenireMoreMenuItem(
          label: t.workspace.refreshCurrentFolder,
          leading: const GlyphIcon(AppGlyphs.refresh),
          onPressed: !_busy
              ? () => _apply((id) => fileManagerRefresh(id: id))
              : null,
        ),
        if (homeEnabled) ...[
          VenireMoreMenuItem(
            label: t.workspace.backHome,
            leading: const GlyphIcon(AppGlyphs.home),
            onPressed: !_busy && snapshot.homePath != null && !snapshot.isHome
                ? () => _apply((id) => fileManagerGoHome(id: id))
                : null,
          ),
          VenireMoreMenuItem(
            label: t.workspace.setHomeHere,
            leading: const GlyphIcon(AppGlyphs.pin),
            onPressed: !_busy && snapshot.canSetHome
                ? () => _setHomePath(snapshot.activePath)
                : null,
          ),
          VenireMoreMenuItem(
            label: t.settings.fileManagerHomePathClear,
            leading: const GlyphIcon(AppGlyphs.lock),
            onPressed: !_busy && snapshot.homePath != null
                ? _clearHomePath
                : null,
            dividerBefore: true,
          ),
        ],
      ],
      build: () => FileManagerNavigation(
        expanded: expandedNavigation,
        busy: _busy,
        loading: _busy,
        canGoBack: activeTab.canGoBack,
        canGoForward: activeTab.canGoForward,
        canGoUp: snapshot.canGoUp,
        homeKey: _homeButtonKey,
        homeEnabled: homeEnabled,
        hasHome: snapshot.homePath != null,
        atHome: snapshot.isHome,
        onNavigateBack: () => _apply((id) => fileManagerGoBack(id: id)),
        onNavigateForward: () => _apply((id) => fileManagerGoForward(id: id)),
        onNavigateUp: () => _apply((id) => fileManagerGoUp(id: id)),
        onGoHome: snapshot.homePath != null
            ? () => _apply((id) => fileManagerGoHome(id: id))
            : () => _setHomePath(snapshot.activePath),
        onHomeMenu: () => _openHomeMenu(snapshot),
        onRefresh: () => _apply((id) => fileManagerRefresh(id: id)),
      ),
    );

    final viewSpec = action(
      id: 'view-mode',
      label: t.workspace.entryStyleLabel(value: snapshot.viewMode.label),
      glyph: snapshot.viewMode.icon,
      selected: true,
      enabled: !_busy,
      defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
      onPressed: null,
      overflowChoices: [
        for (final mode in FileManagerViewMode.values)
          VenireMoreMenuItem(
            label: mode.label,
            leading: GlyphIcon(mode.icon),
            checked: mode == snapshot.viewMode,
            onPressed: () {
              _canvasKey.currentState?.showLegacyView();
              _apply((id) => fileManagerSetViewMode(id: id, mode: mode));
            },
          ),
      ],
      build: () => popup(
        tooltip: t.workspace.entryStyleLabel(value: snapshot.viewMode.label),
        glyph: snapshot.viewMode.icon,
        items: [
          for (final mode in FileManagerViewMode.values)
            CommonPopupMenuItem(
              label: mode.label,
              glyph: mode.icon,
              checked: mode == snapshot.viewMode,
              onPressed: () {
                _canvasKey.currentState?.showLegacyView();
                _apply((id) => fileManagerSetViewMode(id: id, mode: mode));
              },
            ),
        ],
      ),
    );

    final sortSpec = action(
      id: 'sort',
      label: t.workspace.sortFieldLabel(value: fields[snapshot.sortField]!.$1),
      glyph: AppGlyphs.sort,
      selected: true,
      enabled: !_busy,
      onPressed: null,
      overflowChoices: [
        for (final field in fields.entries)
          VenireMoreMenuItem(
            label: field.value.$1,
            leading: GlyphIcon(field.value.$2),
            checked: field.key == snapshot.sortField,
            onPressed: () => _apply(
              (id) => fileManagerSetSort(
                id: id,
                field: field.key,
                order: snapshot.sortOrder,
              ),
            ),
          ),
        VenireMoreMenuItem(
          label: snapshot.sortOrder == FileManagerSortOrder.ascending
              ? t.workspace.switchDescending
              : t.workspace.switchAscending,
          leading: GlyphIcon(
            snapshot.sortOrder == FileManagerSortOrder.ascending
                ? AppGlyphs.arrowDown
                : AppGlyphs.arrowUp,
          ),
          onPressed: () => _apply(
            (id) => fileManagerSetSort(
              id: id,
              field: snapshot.sortField,
              order: snapshot.sortOrder == FileManagerSortOrder.ascending
                  ? FileManagerSortOrder.descending
                  : FileManagerSortOrder.ascending,
            ),
          ),
        ),
      ],
      build: () => popup(
        tooltip: t.workspace.sortFieldLabel(
          value: fields[snapshot.sortField]!.$1,
        ),
        glyph: AppGlyphs.sort,
        items: [
          for (final field in fields.entries)
            CommonPopupMenuItem(
              label: field.value.$1,
              glyph: field.value.$2,
              checked: field.key == snapshot.sortField,
              onPressed: () => _apply(
                (id) => fileManagerSetSort(
                  id: id,
                  field: field.key,
                  order: snapshot.sortOrder,
                ),
              ),
            ),
          const CommonPopupMenuItem.divider(),
          CommonPopupMenuItem(
            label: snapshot.sortOrder == FileManagerSortOrder.ascending
                ? t.workspace.switchDescending
                : t.workspace.switchAscending,
            glyph: snapshot.sortOrder == FileManagerSortOrder.ascending
                ? AppGlyphs.arrowDown
                : AppGlyphs.arrowUp,
            onPressed: () => _apply(
              (id) => fileManagerSetSort(
                id: id,
                field: snapshot.sortField,
                order: snapshot.sortOrder == FileManagerSortOrder.ascending
                    ? FileManagerSortOrder.descending
                    : FileManagerSortOrder.ascending,
              ),
            ),
          ),
          CommonPopupMenuItem(
            label: t.workspace.temporarySort,
            glyph: AppGlyphs.hourglass,
            checked: snapshot.sortTemporary,
            onPressed: snapshot.canSortPreference
                ? () => _apply(
                    (id) => fileManagerSetSortTemporary(
                      id: id,
                      enabled: !snapshot.sortTemporary,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );

    final layoutSpec = action(
      id: 'layout-mode',
      label: t.workspace.contentLayoutLabel(value: snapshot.layoutMode.label),
      glyph: snapshot.layoutMode.icon,
      selected: true,
      enabled: !_busy,
      onPressed: null,
      overflowChoices: [
        for (final mode in FileManagerLayoutMode.values)
          VenireMoreMenuItem(
            label: mode.label,
            leading: GlyphIcon(mode.icon),
            checked: mode == snapshot.layoutMode,
            onPressed: () =>
                _apply((id) => fileManagerSetLayoutMode(id: id, mode: mode)),
          ),
      ],
      build: () => popup(
        tooltip: t.workspace.contentLayoutLabel(
          value: snapshot.layoutMode.label,
        ),
        glyph: snapshot.layoutMode.icon,
        items: [
          for (final mode in FileManagerLayoutMode.values)
            CommonPopupMenuItem(
              label: mode.label,
              glyph: mode.icon,
              checked: mode == snapshot.layoutMode,
              onPressed: () =>
                  _apply((id) => fileManagerSetLayoutMode(id: id, mode: mode)),
            ),
        ],
      ),
    );

    final filterChoices = [
      for (final filter in filters.entries)
        VenireMoreMenuItem(
          label: filter.value.$1,
          leading: GlyphIcon(filter.value.$2),
          checked: filter.key == snapshot.entryFilter,
          onPressed: () => _apply(
            (id) => fileManagerSetEntryFilter(id: id, filter: filter.key),
          ),
        ),
    ];
    final filterSpec = action(
      id: 'entry-filter',
      label: t.workspace.filterTypeLabel(
        value: filters[snapshot.entryFilter]!.$1,
      ),
      glyph: AppGlyphs.category,
      selected: snapshot.entryFilter != FileManagerEntryFilter.all,
      enabled: !_busy,
      defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
      onPressed: null,
      overflowChoices: filterChoices,
      build: () => popup(
        tooltip: t.workspace.filterTypeLabel(
          value: filters[snapshot.entryFilter]!.$1,
        ),
        glyph: AppGlyphs.category,
        items: [
          for (final filter in filters.entries)
            CommonPopupMenuItem(
              label: filter.value.$1,
              glyph: filter.value.$2,
              checked: filter.key == snapshot.entryFilter,
              onPressed: () => _apply(
                (id) => fileManagerSetEntryFilter(id: id, filter: filter.key),
              ),
            ),
        ],
      ),
    );

    final depthChoices = [
      for (final depth in [1, 2, 3, 5, 10, 32])
        VenireMoreMenuItem(
          label: depthLabel(depth),
          leading: const GlyphIcon(AppGlyphs.passThrough),
          checked: snapshot.maxDepth == depth,
          onPressed: () =>
              _apply((id) => fileManagerSetMaxDepth(id: id, depth: depth)),
        ),
    ];
    final depthSpec = action(
      id: 'penetration-depth',
      label: t.workspace.passthroughDepthLabel(
        value: depthLabel(snapshot.maxDepth),
      ),
      glyph: AppGlyphs.passThrough,
      selected: snapshot.maxDepth != 6,
      enabled: !_busy,
      defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
      onPressed: null,
      overflowChoices: depthChoices,
      build: () => popup(
        tooltip: t.workspace.passthroughDepthLabel(
          value: depthLabel(snapshot.maxDepth),
        ),
        glyph: AppGlyphs.passThrough,
        items: [
          for (final depth in [1, 2, 3, 5, 10, 32])
            CommonPopupMenuItem(
              label: depthLabel(depth),
              glyph: AppGlyphs.passThrough,
              checked: snapshot.maxDepth == depth,
              onPressed: () =>
                  _apply((id) => fileManagerSetMaxDepth(id: id, depth: depth)),
            ),
        ],
      ),
    );

    final breadcrumbSpec = VenireTopWorkspaceActionSpec(
      id: 'breadcrumbs',
      label: t.workspace.pathLabel,
      tooltip: t.workspace.pathLabel,
      icon: const GlyphIcon(AppGlyphs.folder),
      contentBuilder: (context, previewOnly) => previewOnly
          ? Tooltip(
              message: snapshot.activePath,
              child: Text(snapshot.activePath),
            )
          : _buildBreadcrumbs(context, snapshot),
      overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
        label: t.workspace.pathActions,
        leading: const GlyphIcon(AppGlyphs.folder),
        subItems: [
          if (snapshot.tabs.length <= 1 && snapshot.canCreateTab) ...[
            VenireMoreMenuItem(
              label: t.workspace.newTab,
              leading: const GlyphIcon(AppGlyphs.add),
              onPressed: previewOnly
                  ? () {}
                  : () => _apply((id) => fileManagerNewTab(id: id)),
            ),
            for (final tab in snapshot.recentlyClosed.reversed)
              VenireMoreMenuItem(
                label: t.workspace.restoreTabTitle(title: tab.title),
                leading: const GlyphIcon(AppGlyphs.history),
                onPressed: previewOnly
                    ? () {}
                    : () => _apply(
                        (id) =>
                            fileManagerReopenClosedTab(id: id, tabId: tab.id),
                      ),
              ),
          ],
          VenireMoreMenuItem(
            label: t.workspace.editPath,
            leading: const GlyphIcon(AppGlyphs.edit),
            onPressed: previewOnly ? () {} : () => _editPath(snapshot),
          ),
        ],
      ),
      defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
    );

    final directSpecs = <VenireTopWorkspaceActionSpec>[
      navigationSpec,
      viewSpec,
      action(
        id: 'wall-presentation',
        label: LibraryPresentationButton.tooltip,
        glyph: AppGlyphs.gradient,
        selected: false,
        enabled: snapshot.layoutMode == FileManagerLayoutMode.content && !_busy,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _openActionCustomizer(
          context,
          snapshot,
          _actionConfig(context),
          initialExtraTabId:
              LibraryEditorialCanvasState.displayWallCustomizerTabId,
        ),
        build: () => LibraryPresentationButton(
          canvasKey: _canvasKey,
          enabled:
              !_busy && snapshot.layoutMode == FileManagerLayoutMode.content,
          onOpenSettings: () => _openActionCustomizer(
            context,
            snapshot,
            _actionConfig(context),
            initialExtraTabId:
                LibraryEditorialCanvasState.displayWallCustomizerTabId,
          ),
        ),
      ),
      sortSpec,
      action(
        id: 'search',
        label: t.workspace.searchSpaceExclude,
        glyph: AppGlyphs.search,
        selected: _searchExpanded || snapshot.searchQuery.isNotEmpty,
        defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
        onPressed: _toggleSearchExpanded,
        build: () => FileManagerToolbarToggleButton(
          glyph: AppGlyphs.search,
          tooltip: _searchExpanded
              ? t.workspace.collapseSearch
              : t.workspace.searchSpaceExclude,
          on: _searchExpanded || snapshot.searchQuery.isNotEmpty,
          onPressed: _toggleSearchExpanded,
        ),
      ),
      layoutSpec,
      toggleAction(
        id: 'passthrough',
        label: snapshot.penetrationEnabled
            ? t.workspace.closePassthroughMode
            : t.workspace.passthroughMode,
        glyph: AppGlyphs.passThrough,
        selected: snapshot.penetrationEnabled,
        onPressed: () => _apply(
          (id) => fileManagerSetPenetration(
            id: id,
            enabled: !snapshot.penetrationEnabled,
          ),
        ),
      ),
      if (_fileOpsEnabled)
        toggleAction(
          id: 'selection-mode',
          label: _selectionModeOn
              ? t.workspace.exitMultiselect
              : t.workspace.multiSelect,
          glyph: AppGlyphs.selectAll,
          selected: _selectionModeOn,
          onPressed: _toggleSelectionMode,
        ),
      toggleAction(
        id: 'quick-switch-bar',
        label: t.workspace.showQuickSwitchBar,
        glyph: AppGlyphs.storage,
        selected: _showRootsBar,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _setShowRootsBar(!_showRootsBar),
      ),
      toggleAction(
        id: 'open-folder-in-new-tab',
        label: t.workspace.openFolderInNewTab,
        glyph: AppGlyphs.layoutTabs,
        selected: _openFolderInNewTab,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _setOpenFolderInNewTab(!_openFolderInNewTab),
      ),
      toggleAction(
        id: 'file-operations',
        label: t.workspace.fileOperations,
        glyph: AppGlyphs.folderCopy,
        selected: _fileOpsEnabled,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _setFileOperationsEnabled(!_fileOpsEnabled),
      ),
      toggleAction(
        id: 'show-hidden-files',
        label: t.workspace.showHiddenFiles,
        glyph: AppGlyphs.eye,
        selected: snapshot.showHiddenFiles,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _apply(
          (id) => fileManagerSetShowHiddenFiles(
            id: id,
            enabled: !snapshot.showHiddenFiles,
          ),
        ),
      ),
      toggleAction(
        id: 'directories-first',
        label: t.workspace.foldersFirst,
        glyph: AppGlyphs.folder,
        selected: snapshot.directoriesFirst,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _apply(
          (id) => fileManagerSetDirectoriesFirst(
            id: id,
            enabled: !snapshot.directoriesFirst,
          ),
        ),
      ),
      toggleAction(
        id: 'show-child-names',
        label: t.workspace.showSubFileNames,
        glyph: AppGlyphs.subtitles,
        selected: snapshot.showChildNames,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _apply(
          (id) => fileManagerSetShowChildNames(
            id: id,
            enabled: !snapshot.showChildNames,
          ),
        ),
      ),
      action(
        id: 'internal-items',
        label: snapshot.internalItemsMode == FileManagerInternalItemsMode.single
            ? t.workspace.subFilesShowOne
            : t.workspace.subFilesShowAll,
        glyph: AppGlyphs.layers,
        selected:
            snapshot.internalItemsMode == FileManagerInternalItemsMode.all,
        enabled: !_busy,
        defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        onPressed: () => _apply(
          (id) => fileManagerSetInternalItemsMode(
            id: id,
            mode:
                snapshot.internalItemsMode ==
                    FileManagerInternalItemsMode.single
                ? FileManagerInternalItemsMode.all
                : FileManagerInternalItemsMode.single,
          ),
        ),
        build: () => FileManagerToolbarToggleButton(
          glyph: AppGlyphs.layers,
          tooltip:
              snapshot.internalItemsMode == FileManagerInternalItemsMode.single
              ? t.workspace.subFilesShowOne
              : t.workspace.subFilesShowAll,
          on: snapshot.internalItemsMode == FileManagerInternalItemsMode.all,
          enabled: !_busy,
          onPressed: () => _apply(
            (id) => fileManagerSetInternalItemsMode(
              id: id,
              mode:
                  snapshot.internalItemsMode ==
                      FileManagerInternalItemsMode.single
                  ? FileManagerInternalItemsMode.all
                  : FileManagerInternalItemsMode.single,
            ),
          ),
        ),
      ),
      depthSpec,
      filterSpec,
      breadcrumbSpec,
    ];
    return directSpecs;
  }

  Widget _buildToolbar(BuildContext context, FileManagerSnapshot snapshot) {
    final config = _actionConfig(context);
    return LayoutBuilder(
      builder: (context, constraints) => _toolbarForWidth(
        context, snapshot, config, constraints.maxWidth,
      ),
    );
  }

  Widget _toolbarForWidth(
    BuildContext context,
    FileManagerSnapshot snapshot,
    VenireTopWorkspaceConfig config,
    double width,
  ) {
    final allSpecs = _allFileManagerActionSpecs(
      context, snapshot,
      expandedNavigation: width >= FileManagerToolbarMetrics.expandedNavigationMinWidth,
    );
    final breadcrumb = allSpecs.firstWhere((spec) => spec.id == 'breadcrumbs');
    final actionSpecs = allSpecs
        .where((spec) => spec.id != 'breadcrumbs')
        .toList();
    final actionRules = config.actions
        .where((rule) => rule.id != 'breadcrumbs')
        .toList();
    final breadcrumbRule = normalizeVenireTopWorkspaceRules(
      configured: config.actions,
      available: [
        (
          id: 'breadcrumbs',
          defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
        ),
      ],
    ).single;
    final overflowBreadcrumb =
        breadcrumbRule.placement == VenireTopWorkspaceItemPlacement.overflow
        ? breadcrumb.overflowItemBuilder?.call(context, false)
        : null;
    return ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              VenireCustomizableActionGroup(
                specs: actionSpecs,
                rules: actionRules,
                extraOverflowItems: [?overflowBreadcrumb],
                displayMode: config.actionDisplayMode,
                onOpenCustomize: () =>
                    _openActionCustomizer(context, snapshot, config),
                customizeActionLabel: t.settings.fileManagerCustomize,
                overflowTooltip: t.common.more,
                height: 40,
                size: ConnectedButtonSize.s,
                spacing: 4,
              ),
              const SizedBox(width: 12),
              Text(
                t.workspace.childCount(n: snapshot.entries.length),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildBreadcrumbRow(
    BuildContext context,
    FileManagerSnapshot snapshot,
  ) {
    final config = _actionConfig(context);
    final rules = normalizeVenireTopWorkspaceRules(
      configured: config.actions,
      available: [
        (
          id: 'breadcrumbs',
          defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
        ),
      ],
    );
    if (rules.single.placement != VenireTopWorkspaceItemPlacement.visible) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: _buildBreadcrumbs(context, snapshot),
    );
  }

  void _toggleSearchExpanded() {
    // ignore: invalid_use_of_protected_member
    setState(() => _searchExpanded = !_searchExpanded);
  }
}
