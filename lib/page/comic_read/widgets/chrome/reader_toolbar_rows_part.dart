part of 'app_bar.dart';

typedef _TopBarIslandBuilder = Widget Function(Widget child, {bool circular});

/// 主行与常驻二级工具栏共用原入口、状态与回调。
///
/// 按 Material 3 Expressive（MD3E）悬浮岛规范重构顶栏：
/// - 多个按钮统一收束为 Venire [ConnectedButtonGroup] 连接按钮组；
/// - 突出图标按钮（返回、设置）接入 Venire 随机几何形状系统（[VenireShapedButton]）；
/// - 全部顶栏项显隐与收纳遵循 [ReaderToolbarCustomizationStore]。
extension _ReaderToolbarRows on _ComicReadAppBarState {
  Widget _buildBackNavIsland(_TopBarIslandBuilder buildIsland) {
    final hasBookSwitch = widget.onSwitchBook != null;
    final hasJumpHistory =
        widget.canJumpHistoryBack || widget.canJumpHistoryForward;
    final scheme = Theme.of(context).colorScheme;
    if (!hasBookSwitch && !hasJumpHistory) {
      return buildIsland(
        Padding(
          padding: const EdgeInsets.all(4),
          child: VenireShapedButton(
            icon: const GlyphIcon(AppGlyphs.arrowBack, size: 20),
            tooltip: t.common.back,
            onPressed: () => Navigator.maybePop(context),
            size: ReaderToolbarMetrics.buttonSize,
            surface: VenireShapeSurface.hero,
            salt: 1,
            backgroundColor: scheme.surfaceContainerHigh,
            foregroundColor: scheme.onSurface,
          ),
        ),
        circular: true,
      );
    }
    return buildIsland(
      Padding(
        padding: const EdgeInsets.all(4),
        child: ConnectedButtonGroup(
          height: ReaderToolbarMetrics.buttonSize,
          size: ConnectedButtonSize.l,
          style: ConnectedButtonStyle.tonal,
          spacing: 2,
          items: [
            ConnectedButtonItem(
              icon: const GlyphIcon(AppGlyphs.arrowBack, size: 20),
              tooltip: t.common.back,
              onPressed: () => Navigator.maybePop(context),
            ),
            if (hasJumpHistory) ...[
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.undo, size: 20),
                tooltip: '返回上次跳转位置',
                enabled: widget.canJumpHistoryBack,
                onPressed: widget.canJumpHistoryBack
                    ? widget.onJumpHistoryBack
                    : null,
              ),
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.arrowForward, size: 20),
                tooltip: '前进到上次返回位置',
                enabled: widget.canJumpHistoryForward,
                onPressed: widget.canJumpHistoryForward
                    ? widget.onJumpHistoryForward
                    : null,
              ),
            ],
            if (hasBookSwitch) ...[
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.skipPrevious, size: 20),
                tooltip: t.workspace.back,
                enabled: widget.canSwitchToPreviousBook,
                onPressed: widget.canSwitchToPreviousBook
                    ? () => widget.onSwitchBook!(false)
                    : null,
              ),
              ConnectedButtonItem(
                icon: const GlyphIcon(AppGlyphs.skipNext, size: 20),
                tooltip: t.workspace.forward,
                enabled: widget.canSwitchToNextBook,
                onPressed: widget.canSwitchToNextBook
                    ? () => widget.onSwitchBook!(true)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTitleCapsuleIsland(
    BuildContext context, {
    required String? bookTitle,
    required _TopBarIslandBuilder buildIsland,
  }) {
    return buildIsland(
      ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: ReaderToolbarMetrics.rowHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: _buildTitle(context, bookTitle: bookTitle),
        ),
      ),
    );
  }

  Widget? _buildViewConnectedGroup({
    required ReaderToolbarCustomization customization,
    required ReaderFitMode fitMode,
    required bool showDownloadEntry,
  }) {
    final items = <ConnectedButtonItem>[];
    for (final panel in kReaderPrimaryToolbarPanels) {
      final actionId = switch (panel) {
        ReaderToolbarPanel.zoom => ReaderTopBarActionIds.zoom,
        ReaderToolbarPanel.rotate => ReaderTopBarActionIds.rotate,
        ReaderToolbarPanel.layout => ReaderTopBarActionIds.layout,
        _ => '',
      };
      if (actionId.isNotEmpty &&
          customization.topPlacementOf(actionId) !=
              ReaderToolbarItemPlacement.visible) {
        continue;
      }
      items.add(
        ConnectedButtonItem(
          icon: GlyphIcon(_readerPanelIcon(panel, fitMode), size: 19),
          tooltip: t.reader.tapToExpandPanel(
            label: _readerPanelLabel(panel, fitMode),
          ),
          selected: _expandedPanel == panel,
          onPressed: () => _togglePanel(panel),
        ),
      );
    }
    if (showDownloadEntry &&
        customization.topPlacementOf(ReaderTopBarActionIds.download) ==
            ReaderToolbarItemPlacement.visible) {
      items.add(
        ConnectedButtonItem(
          icon: const GlyphIcon(AppGlyphs.download, size: 19),
          tooltip: t.comicInfo.download,
          onPressed: () => unawaited(_downloadComic()),
        ),
      );
    }
    if (items.isEmpty) return null;
    return ConnectedButtonGroup(
      height: 44,
      size: ConnectedButtonSize.m,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      items: items,
    );
  }

  Widget? _buildWindowConnectedGroup({
    required ReaderToolbarCustomization customization,
    required ReadSettingState readSetting,
    required GlobalSettingCubit cubit,
  }) {
    final items = <ConnectedButtonItem>[
      if (widget.onToggleFullscreen != null &&
          customization.topPlacementOf(ReaderTopBarActionIds.fullscreen) ==
              ReaderToolbarItemPlacement.visible)
        ConnectedButtonItem(
          icon: GlyphIcon(
            widget.isDesktopFullscreen
                ? AppGlyphs.fullscreenExit
                : AppGlyphs.fullscreen,
            size: 19,
          ),
          tooltip: widget.isDesktopFullscreen
              ? t.reader.exitFullscreen
              : t.reader.enterFullscreen,
          selected: widget.isDesktopFullscreen,
          onPressed: widget.onToggleFullscreen,
        ),
      if (customization.topPlacementOf(ReaderTopBarActionIds.pinTopBar) ==
          ReaderToolbarItemPlacement.visible)
        ConnectedButtonItem(
          icon: const GlyphIcon(AppGlyphs.pin, size: 19),
          tooltip: readSetting.topBarPinned
              ? t.reader.unpinTopBar
              : t.reader.pinTopBar,
          selected: readSetting.topBarPinned,
          onPressed: () => cubit.updateReadSetting(
            (s) => s.copyWith(topBarPinned: !s.topBarPinned),
          ),
        ),
    ];
    if (items.isEmpty) return null;
    return ConnectedButtonGroup(
      height: 44,
      size: ConnectedButtonSize.m,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      items: items,
    );
  }

  Widget _buildPrimaryToolbar({
    required BuildContext context,
    required ReadSettingState readSetting,
    required GlobalSettingCubit cubit,
    required ReaderToolbarTier tier,
    required bool secondaryRow,
    required ReaderFitMode fitMode,
    required String? bookTitle,
    required bool showDownloadEntry,
    required double availableWidth,
    required double maxHeight,
    required _TopBarIslandBuilder buildIsland,
  }) {
    final customization = ReaderToolbarCustomizationStore.instance.value;
    final showReadingMode =
        customization.topPlacementOf(ReaderTopBarActionIds.readingMode) ==
        ReaderToolbarItemPlacement.visible;
    final showUpscale =
        customization.topPlacementOf(ReaderTopBarActionIds.upscale) ==
        ReaderToolbarItemPlacement.visible;
    final showTranslate =
        customization.topPlacementOf(ReaderTopBarActionIds.translate) ==
        ReaderToolbarItemPlacement.visible;

    final inlineView = tier.keepsViewControlsInline;
    final inlineWindow = tier.keepsWindowControlsInline;
    final chipWidth = availableWidth - (showDownloadEntry ? 44 : 0);
    final hasExternalActions = ReaderExternalSourceActions.hasActionsFor(
      widget.from,
      widget.comicId,
    );
    final paneWidth = availableWidth + 16;
    final showExternalInTopBar =
        hasExternalActions &&
        customization.showExternalSourceActions &&
        paneWidth >= 600;
    final usesSpaciousSplitRow =
        (showExternalInTopBar && paneWidth < 1560) ||
        (!showExternalInTopBar && paneWidth >= 880 && paneWidth < 1320);

    if (availableWidth < 520 || usesSpaciousSplitRow) {
      final isCompactMobile = availableWidth < 520;
      final canHostDemotedOnSplitRow =
          usesSpaciousSplitRow &&
          maxHeight >= ReaderTopBarStyleLimits.secondaryRowMinHeight;
      final effectiveInlineView = inlineView || canHostDemotedOnSplitRow;
      final effectiveInlineWindow = inlineWindow || canHostDemotedOnSplitRow;

      final viewGroup = effectiveInlineView
          ? _buildViewConnectedGroup(
              customization: customization,
              fitMode: fitMode,
              showDownloadEntry: showDownloadEntry,
            )
          : null;
      final windowGroup = effectiveInlineWindow
          ? _buildWindowConnectedGroup(
              customization: customization,
              readSetting: readSetting,
              cubit: cubit,
            )
          : null;

      final enhancementControls = <Widget>[
        if (viewGroup != null) viewGroup,
        if (showReadingMode)
          _buildLayoutGroup(
            context,
            readSetting: readSetting,
            cubit: cubit,
            tier: tier,
          ),
        if (showUpscale)
          ReaderUpscaleStatusChip(
            availableWidth: chipWidth,
            onOpenUpscaleDrawer: widget.onToggleUpscaleDrawer,
          ),
        if (showTranslate) ...[
          ReaderTranslatedPageChip(availableWidth: chipWidth),
          ReaderOnlineTranslatedPageChip(availableWidth: chipWidth),
        ],
        if (windowGroup != null) windowGroup,
      ];

      final hasAnyEnhancement = enhancementControls.isNotEmpty;
      final enhancementIsland = hasAnyEnhancement
          ? buildIsland(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: isCompactMobile
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ReaderToolbarGroup(
                          children: [
                            if (viewGroup != null) viewGroup,
                            if (showReadingMode)
                              _buildLayoutGroup(
                                context,
                                readSetting: readSetting,
                                cubit: cubit,
                                tier: tier,
                              ),
                            if (showUpscale)
                              ReaderToolbarOptionalSlot(
                                gap: ReaderToolbarMetrics.gapWithinGroup,
                                child: ReaderUpscaleStatusChip(
                                  availableWidth: chipWidth,
                                  onOpenUpscaleDrawer:
                                      widget.onToggleUpscaleDrawer,
                                ),
                              ),
                            if (showTranslate) ...[
                              ReaderToolbarOptionalSlot(
                                gap: ReaderToolbarMetrics.gapWithinGroup,
                                child: ReaderTranslatedPageChip(
                                  availableWidth: chipWidth,
                                ),
                              ),
                              ReaderToolbarOptionalSlot(
                                gap: ReaderToolbarMetrics.gapWithinGroup,
                                child: ReaderOnlineTranslatedPageChip(
                                  availableWidth: chipWidth,
                                ),
                              ),
                            ],
                            if (windowGroup != null) windowGroup,
                          ],
                        ),
                      )
                    : Wrap(
                        spacing: ReaderToolbarMetrics.gapWithinGroup,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.center,
                        children: enhancementControls,
                      ),
              ),
            )
          : null;

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _buildBackNavIsland(buildIsland),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTitleCapsuleIsland(
                  context,
                  bookTitle: bookTitle,
                  buildIsland: buildIsland,
                ),
              ),
              const SizedBox(width: 8),
              buildIsland(
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: SizedBox(
                    height: ReaderToolbarMetrics.buttonSize,
                    child: ReaderToolbarGroup(
                      children: [
                        _ReaderToolbarOverflowButton(
                          items: _buildOverflowItems(
                            context,
                            readSetting: readSetting,
                            cubit: cubit,
                            fitMode: fitMode,
                            inlineView: effectiveInlineView,
                            inlineWindow: effectiveInlineWindow,
                            secondaryRow: secondaryRow,
                            isAutoScrollPaused:
                                widget.isAutoReadPaused?.call() ?? false,
                            showDownloadEntry: showDownloadEntry,
                            bookTitle: bookTitle,
                          ),
                        ),
                        ReaderToolbarIconButton(
                          icon: AppGlyphs.sliders,
                          useRandomShape: true,
                          shapeSurface: VenireShapeSurface.mediaAccent,
                          shapeSalt: 3,
                          tooltip: t.reader.settings,
                          onPressed: () => showReaderSettingsSheet(
                            context,
                            changePageIndex: widget.changePageIndex,
                            onLandscapeChanged: widget.onLandscapeChanged,
                            source: widget.from,
                            comicId: widget.comicId,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (enhancementIsland != null || showExternalInTopBar) ...[
            SizedBox(height: isCompactMobile ? 6 : 8),
            if (!showExternalInTopBar && enhancementIsland != null)
              Center(child: enhancementIsland)
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  if (showExternalInTopBar)
                    ReaderExternalSourceActions(
                      source: widget.from,
                      comicId: widget.comicId,
                      floatingPill: true,
                      buttonSize: ReaderToolbarMetrics.buttonSize,
                    ),
                  if (enhancementIsland != null) enhancementIsland,
                ],
              ),
          ],
        ],
      );
    }

    // 宽屏：一行横向展开为 4 座独立悬浮岛：
    // [返回岛]  [标题胶囊]  [外部源专属岛(如有)]  [阅读器工具岛]
    final wideViewGroup = inlineView
        ? _buildViewConnectedGroup(
            customization: customization,
            fitMode: fitMode,
            showDownloadEntry: showDownloadEntry,
          )
        : null;
    final wideWindowGroup = inlineWindow
        ? _buildWindowConnectedGroup(
            customization: customization,
            readSetting: readSetting,
            cubit: cubit,
          )
        : null;

    return Row(
      children: [
        _buildBackNavIsland(buildIsland),
        const SizedBox(width: 8),
        Expanded(
          child: _buildTitleCapsuleIsland(
            context,
            bookTitle: bookTitle,
            buildIsland: buildIsland,
          ),
        ),
        if (showExternalInTopBar) ...[
          const SizedBox(width: 8),
          buildIsland(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: ReaderExternalSourceActions(
                source: widget.from,
                comicId: widget.comicId,
                buttonSize: ReaderToolbarMetrics.buttonSize,
              ),
            ),
          ),
        ],
        const SizedBox(width: 8),
        buildIsland(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: SizedBox(
              height: ReaderToolbarMetrics.buttonSize,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (wideViewGroup != null) ...[
                    wideViewGroup,
                    const SizedBox(
                      width: ReaderToolbarMetrics.gapBetweenGroups,
                    ),
                  ],
                  if (showReadingMode) ...[
                    _buildLayoutGroup(
                      context,
                      readSetting: readSetting,
                      cubit: cubit,
                      tier: tier,
                    ),
                    const SizedBox(
                      width: ReaderToolbarMetrics.gapBetweenGroups,
                    ),
                  ],
                  ReaderToolbarGroup(
                    children: [
                      if (showUpscale)
                        ReaderToolbarOptionalSlot(
                          gap: ReaderToolbarMetrics.gapWithinGroup,
                          child: ReaderUpscaleStatusChip(
                            availableWidth: chipWidth,
                            onOpenUpscaleDrawer: widget.onToggleUpscaleDrawer,
                          ),
                        ),
                      if (showTranslate) ...[
                        ReaderToolbarOptionalSlot(
                          gap: ReaderToolbarMetrics.gapWithinGroup,
                          child: ReaderTranslatedPageChip(
                            availableWidth: chipWidth,
                          ),
                        ),
                        ReaderToolbarOptionalSlot(
                          gap: ReaderToolbarMetrics.gapWithinGroup,
                          child: ReaderOnlineTranslatedPageChip(
                            availableWidth: chipWidth,
                          ),
                        ),
                      ],
                      if (wideWindowGroup != null) wideWindowGroup,
                      _ReaderToolbarOverflowButton(
                        items: _buildOverflowItems(
                          context,
                          readSetting: readSetting,
                          cubit: cubit,
                          fitMode: fitMode,
                          inlineView: inlineView,
                          inlineWindow: inlineWindow,
                          secondaryRow: secondaryRow,
                          isAutoScrollPaused:
                              widget.isAutoReadPaused?.call() ?? false,
                          showDownloadEntry: showDownloadEntry,
                          bookTitle: bookTitle,
                        ),
                      ),
                      ReaderToolbarIconButton(
                        icon: AppGlyphs.sliders,
                        useRandomShape: true,
                        shapeSurface: VenireShapeSurface.mediaAccent,
                        shapeSalt: 3,
                        tooltip: t.reader.settings,
                        onPressed: () => showReaderSettingsSheet(
                          context,
                          changePageIndex: widget.changePageIndex,
                          onLandscapeChanged: widget.onLandscapeChanged,
                          source: widget.from,
                          comicId: widget.comicId,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 第二行：这一档从主行让出去的那几组，以 ConnectedButtonGroup 紧凑停靠。
  Widget _buildSecondaryToolbar({
    required BuildContext context,
    required ReadSettingState readSetting,
    required GlobalSettingCubit cubit,
    required ReaderToolbarTier tier,
    required ReaderFitMode fitMode,
    required String? bookTitle,
    required bool showDownloadEntry,
  }) {
    final customization = ReaderToolbarCustomizationStore.instance.value;
    final viewGroup = !tier.keepsViewControlsInline
        ? _buildViewConnectedGroup(
            customization: customization,
            fitMode: fitMode,
            showDownloadEntry: showDownloadEntry,
          )
        : null;
    final windowGroup = !tier.keepsWindowControlsInline
        ? _buildWindowConnectedGroup(
            customization: customization,
            readSetting: readSetting,
            cubit: cubit,
          )
        : null;
    final children = <Widget>[
      if (viewGroup != null) viewGroup,
      if (windowGroup != null) windowGroup,
    ];

    if (children.isEmpty) return const SizedBox.shrink();

    return ReaderToolbarPanelRow(floating: true, children: children);
  }
}
