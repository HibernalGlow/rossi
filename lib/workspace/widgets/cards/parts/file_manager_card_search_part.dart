part of '../file_manager_card.dart';

// 从 class _FileManagerCardState 搬出的方法组；extension 与宿主类同库，可直接访问私有成员。
extension _FileManagerCardSearchPart on _FileManagerCardState {
  /// 丢掉还没发出的那一次搜索。
  ///
  /// 必须是任何显式动作的第一步：防抖里的搜索一旦晚于用户的点击发出，
  /// 它就会成为「最后发请求的人」，把点击那份快照当成陈旧结果丢掉 ——
  /// 表现是双击归档后 Reader 没起来。
  void _cancelPendingSearch() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
  }

  /// 一轮输入只创建一个结果页签，源目录与先前保存的搜索保持原样。
  /// 创建期间继续输入时，等页签就绪后再提交最新文本，避免丢字或连开多个页签。
  Future<void> _searchInTab(String query, {bool commit = false}) async {
    _cancelPendingSearch();
    final opening = _searchTabCreation;
    if (opening != null) {
      if (commit && query.trim() == _openingSearchQuery?.trim()) {
        _commitOpeningSearch = true;
      }
      await opening;
      if (!mounted || query != _searchController.text) return;
      if (_snapshot?.searchQuery == query.trim()) return;
    }
    if (_disposed || _sessionId == null || _busy) return;
    if (_snapshot?.activeTabId == _liveSearchTabId) {
      await _submitSearch(query, commit: commit);
      return;
    }
    if (query.trim().isEmpty) return;
    _openingSearchQuery = query;
    _commitOpeningSearch = commit;
    final creation = _openSearchTab(query);
    _searchTabCreation = creation;
    try {
      await creation;
    } finally {
      _searchTabCreation = null;
      _openingSearchQuery = null;
    }
  }

  /// 搜索专用的提交通道：**不走 [_apply] 的 `_busy` 门控**。
  ///
  /// `_busy` 会同时禁用输入框、列表和整排工具键，那是给「一次动作把目录换掉」
  /// 准备的。增量搜索每敲一个字都要跑一遍，套用同一道闸就打不了字。
  /// 陈旧守卫（[_requestSerial]）仍然共用 —— 快照是全量状态，后发优先。
  /// [commit] 为真表示这是用户**主动**定下的搜索（回车、点历史词），才进历史；
  /// 防抖那一路只是边打边看，进历史会让下拉变成前缀垃圾堆。
  Future<void> _submitSearch(String query, {bool commit = false}) async {
    final id = _sessionId;
    if (id == null || _disposed) return;
    _cancelPendingSearch();
    _pendingSearchQuery = query;
    final serial = ++_requestSerial;
    // ignore: invalid_use_of_protected_member
    if (!_searchPending) setState(() => _searchPending = true);
    try {
      final snapshot = await fileManagerSetSearchQuery(id: id, query: query);
      if (!mounted || serial != _requestSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchPending = false;
        _acceptSnapshot(snapshot);
      });
      if (commit && query.trim().isNotEmpty) {
        await _recordSearchHistory(query);
      }
    } catch (error) {
      if (!mounted || serial != _requestSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _searchPending = false);
      _showError(error);
    }
  }

  Future<void> _openSearchTab(String query) async {
    final id = _sessionId;
    if (id == null || _disposed || query.trim().isEmpty || _busy) return;
    _cancelPendingSearch();
    _pendingSearchQuery = query;
    ++_searchSerial;
    final serial = ++_requestSerial;
    // ignore: invalid_use_of_protected_member
    setState(() {
      _busy = true;
      _searchPending = true;
      _searchRunning = false;
      _endSearchFeedback();
    });
    try {
      await fileManagerCancelSearch(id: id);
      await _configureNewTabs(id);
      final next = await fileManagerSearchInNewTab(id: id, query: query);
      if (!mounted || serial != _requestSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _busy = false;
        _searchPending = false;
        _liveSearchTabId = next.activeTabId;
        _acceptSnapshot(next);
      });
      if (!_isRecursiveSearch(next)) unawaited(_runSearch(next));
      if (_commitOpeningSearch) await _recordSearchHistory(query);
    } catch (error) {
      if (!mounted || serial != _requestSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _searchPending = false);
      _showError(error);
    }
  }

  Future<void> _recordSearchHistory(String query) async {
    try {
      await fileManagerRecordSearchHistory(query: query);
    } catch (_) {
      // 历史是辅助信息：写不进去（SQLite 被占、路径没解析出来）不该让刚出结果的
      // 搜索冒一个红条，更不该把已经拿到的命中丢掉。
    }
  }

  Future<void> _clearSearchHistory() async {
    try {
      await fileManagerClearSearchHistory();
      if (!mounted) return;
      showInfoToast(t.workspace.searchHistoryCleared, context: context);
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  /// 「递归搜索模式」：只在**确实有查询**且**开了含子目录**时成立。
  ///
  /// 只搜当前一层时不需要另一套结果列表 —— 那一层的过滤已经由 Rust 的 `entries`
  /// 做完并带着子文件名/穿透投影，另起一份只会让两种视图各说各话。
  bool _isRecursiveSearch(FileManagerSnapshot snapshot) =>
      snapshot.searchQuery.isNotEmpty &&
      (snapshot.searchIncludeSubfolders || snapshot.searchActive);

  /// 会让一次递归搜索作废的条件集合。
  ///
  /// 逐项去挂触发点（类型筛选、排序、隐藏项、层数……）一定会漏，改成「条件变了
  /// 就跑一次」：签名一致时什么都不发，用户连续敲字也只在他真正改动的时刻重扫。
  String _searchSignatureOf(FileManagerSnapshot snapshot) {
    return [
      snapshot.activePath,
      snapshot.activeTabId,
      snapshot.searchQuery,
      snapshot.searchIncludeSubfolders,
      snapshot.searchMaxDepth,
      snapshot.searchInPath,
      snapshot.searchOrMode,
      snapshot.entryFilter.name,
      snapshot.sortField.name,
      snapshot.sortOrder.name,
      snapshot.directoriesFirst,
      snapshot.showHiddenFiles,
    ].join('\x1F');
  }

  /// 跑一次搜索。返回的是**快照**：命中由 Rust 写进当前页签，卡片只负责画它。
  ///
  /// 不参与 [_requestSerial]：那个序号管的是「别用旧快照盖掉新目录」，而遍历不改
  /// 目录。它用自己的序号，配合 [_searchSignature] 决定这一次还要不要画出来。
  Future<void> _runSearch(FileManagerSnapshot snapshot) async {
    final id = _sessionId;
    if (id == null || _disposed) return;
    final serial = ++_searchSerial;
    // ignore: invalid_use_of_protected_member
    setState(() => _searchRunning = true);
    _beginSearchFeedback(id);
    try {
      final next = await fileManagerSearch(id: id);
      if (!mounted || serial != _searchSerial) return;
      // 遍历期间用户可能已经改了词或切走：条件签名一变，这批结果就不是现在要看的了。
      if (_searchSignatureOf(next) != _searchSignature) {
        // ignore: invalid_use_of_protected_member
        setState(() {
          _searchRunning = false;
          _endSearchFeedback();
        });
        return;
      }
      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchRunning = false;
        _endSearchFeedback();
        _acceptSnapshot(next);
      });
    } catch (error) {
      if (!mounted || serial != _searchSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchRunning = false;
        _endSearchFeedback();
      });
      _showError(error);
    }
  }

  /// 遍历开始：先等 250ms，确认它是**慢的那一种**再亮引导条。
  ///
  /// 「接着打字」走的是核心里的就地收窄，几十毫秒就回来 —— 为它闪一下进度条反而像卡了。
  /// 250ms 这个闸门借的是 MD3 对进度指示的分寸：短等待不打扰、长等待必须给出反馈。
  void _beginSearchFeedback(BigInt id) {
    _endSearchFeedback();
    _searchScannedLive = 0;
    _searchSlowTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted || !_searchRunning) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _searchSlow = true);
      _searchProgressPoll = Timer.periodic(
        const Duration(milliseconds: 300),
        (_) => _pollSearchProgress(id),
      );
    });
  }

  /// 遍历结束：收掉计时器与引导条。**不自己 setState** —— 调用方都在 setState 里。
  void _endSearchFeedback() {
    _searchSlowTimer?.cancel();
    _searchSlowTimer = null;
    _searchProgressPoll?.cancel();
    _searchProgressPoll = null;
    _searchProgressInFlight = false;
    _searchScannedLive = 0;
    _searchSlow = false;
  }

  /// 问一次「已扫多少条」。
  ///
  /// 慢盘上一次整库遍历要几十秒，数字自己往上走是「它在干活」最直接的证据；
  /// 读不到就当这一轮没有数字（进度是辅助信息，不该让搜索本身冒红）。
  Future<void> _pollSearchProgress(BigInt id) async {
    if (_searchProgressInFlight || !_searchRunning || _disposed) return;
    _searchProgressInFlight = true;
    try {
      final scanned = await fileManagerSearchProgress(id: id);
      if (mounted && _searchRunning && scanned != _searchScannedLive) {
        // ignore: invalid_use_of_protected_member
        setState(() => _searchScannedLive = scanned);
      }
    } catch (_) {
      // 同上：这一轮没有数字，下一次轮询会再试。
    } finally {
      _searchProgressInFlight = false;
    }
  }

  Future<void> _cancelSearch() async {
    final id = _sessionId;
    if (id == null) return;
    // 只发中止请求：剩下的交给 `_runSearch` 那条 future，它会带着
    // `cancelled` 标记正常返回，界面据此说明结果是部分扫过的。
    await fileManagerCancelSearch(id: id);
  }

  /// 层数档位在 chip 上循环：3 → 6 → 12 → 3（12 是核心 `MAX_SEARCH_DEPTH` 的夹值，
  /// 再深会被它压回来，所以不该由 Dart 自己发明第四个档位）。
  Future<void> _cycleSearchDepth(FileManagerSnapshot snapshot) async {
    final index = _searchDepths.indexOf(snapshot.searchMaxDepth);
    final next = _searchDepths[(index + 1) % _searchDepths.length];
    if (next == snapshot.searchMaxDepth) return;
    await _applySearchAction(
      (id) => fileManagerSetSearchMaxDepth(id: id, depth: next),
    );
  }

  /// 搜索行上的动作（条件开关、存为页签、回到目录）。
  ///
  /// 先丢掉还在排队的那一次键入：这些动作是用户**决定**下来的，不能让一个
  /// 晚到的防抖请求把它们的结果当成陈旧数据丢掉。
  Future<void> _applySearchAction(
    Future<FileManagerSnapshot> Function(BigInt id) action,
  ) async {
    _cancelPendingSearch();
    await _apply(action);
  }

  /// 可折叠搜索框：由工具栏的搜索键展开；已有生效查询时强制显示。
  ///
  /// 输入即搜（防抖 [_searchDebounceDuration]），首次查询创建独立结果页签。
  /// 回车或历史点选确认搜索；继续输入复用本轮结果页签。
  /// 匹配语法由 Rust 侧的 `search_query` 定义：空格分词求交、`-词` 排除、
  /// `"带空格"` 当一个词。
  Widget _buildSearchField(BuildContext context, FileManagerSnapshot snapshot) {
    return SearchHistoryField(
      history: CallbackSearchHistoryStore(
        scope: 'file-manager',
        read: () => fileManagerSearchHistory(limit: 32),
        write: (_) {}, // 搜索成功创建页签后，由 _openSearchTab 记录。
        reset: _clearSearchHistory,
      ),
      recordOnBlur: false,
      controller: _searchController,
      focusNode: _searchFocus,
      autofocus: snapshot.searchQuery.isEmpty,
      style: Theme.of(context).textTheme.bodySmall,
      decoration: InputDecoration(
        isDense: true,
        hintText: t.workspace.searchSyntaxHint,
        prefixIcon: const GlyphIcon(AppGlyphs.search, size: 18),
        suffixIcon: _searchRunning
            ? IconButton(
                tooltip: t.workspace.abortRecursiveSearch,
                icon: const GlyphIcon(AppGlyphs.stopCircle, size: 16),
                onPressed: _cancelSearch,
              )
            : _searchPending
            ? const Padding(
                padding: EdgeInsets.all(10),
                child: M3ELoadingIndicator(size: 24),
              )
            : IconButton(
                tooltip: t.workspace.clearSearchAndCollapse,
                icon: const GlyphIcon(AppGlyphs.close, size: 16),
                onPressed: () {
                  _searchController.clear();
                  _searchInTab('');
                  // ignore: invalid_use_of_protected_member
                  setState(() => _searchExpanded = false);
                },
              ),
      ),
      onChanged: _scheduleSearch,
      onSubmitted: (query) => _searchInTab(query, commit: true),
    );
  }

  /// 遍历进行中的引导：MD3 的不定式线性进度条 + 实时「已扫 N 条」。
  ///
  /// 两个讲究：
  /// - **位置**在输入框正下方，而不是选项行末尾 —— 选项行横向滚动，窄卡片上它不在视口里；
  /// - **数字**来自核心真实计数（`fileManagerSearchProgress`），不是猜的百分比：
  ///   树的规模在遍历前是无从知道的，编一个进度百分比只会骗人。
  Widget _buildSearchProgress(BuildContext context) {
    final theme = Theme.of(context);
    final scanned = _searchScannedLive;
    final label = scanned > 0
        ? t.workspace.recursiveSearchScanned(
            scanned: _formatScannedCount(scanned),
          )
        : t.workspace.recursiveSearching;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const M3EProgressIndicator.linear(strokeWidth: 3),
        const SizedBox(height: 4),
        Text(
          t.workspace.slowScanNote(label: label),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  /// 大数按中文读法折成「万」：14.6 万比 145827 好认，也不会把这一行撑开。
  String _formatScannedCount(int scanned) => scanned >= 10000
      ? t.workspace.tenThousandRecords(v: (scanned / 10000).toStringAsFixed(1))
      : '$scanned 条';

  /// 搜索选项行：递归开关 + 命中统计。窄卡片下横向滚动，与工具栏同一策略。
  Widget _buildSearchOptions(
    BuildContext context,
    FileManagerSnapshot snapshot,
  ) {
    final theme = Theme.of(context);
    final searching = snapshot.searchQuery.isNotEmpty;
    // 统计读的是快照：命中的正本在页签里，重建卡片也还在。
    //
    // 遍历进行中的说明**不在这里**：这一行是横向滚动的，窄卡片上它经常不在视口里，
    // 而「看不到任何动画」正是从那儿来的。进行中的引导搬到了输入框正下方
    // （`_buildSearchProgress`，那一行永远可见）。
    final status =
        !searching || !snapshot.searchIncludeSubfolders || _searchSlow
        ? null
        : snapshot.searchActive
        ? [
            t.workspace.searchHits(n: snapshot.searchMatched),
            t.workspace.searchScanned(n: snapshot.searchScanned),
            if (snapshot.searchTruncated) t.workspace.limitReached,
            if (snapshot.searchCancelled) t.workspace.aborted,
            if (snapshot.searchDepthLimited)
              t.workspace.notSearchedBelow(n: snapshot.searchMaxDepth),
          ].join(' · ')
        : null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: Text(t.workspace.includeSubdirs),
            tooltip: t.workspace.recursiveSearchHint,
            selected: snapshot.searchIncludeSubfolders,
            visualDensity: VisualDensity.compact,
            onSelected: (enabled) => _applySearchAction(
              (id) => fileManagerSetSearchIncludeSubfolders(
                id: id,
                enabled: enabled,
              ),
            ),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            label: Text(t.workspace.matchPath),
            tooltip: t.workspace.matchRelativePath,
            selected: snapshot.searchInPath,
            visualDensity: VisualDensity.compact,
            onSelected: (enabled) => _applySearchAction(
              (id) => fileManagerSetSearchInPath(id: id, enabled: enabled),
            ),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            label: Text(t.workspace.anyToken),
            tooltip: t.workspace.searchAnyToken,
            selected: snapshot.searchOrMode,
            visualDensity: VisualDensity.compact,
            onSelected: (enabled) => _applySearchAction(
              (id) => fileManagerSetSearchOrMode(id: id, enabled: enabled),
            ),
          ),
          // 层数上限是「搜不到」与「没有」之间最容易混的一处，所以既露出当前档位，
          // 也给一个不用去设置页就能改的入口。
          if (snapshot.searchIncludeSubfolders) ...[
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(
                t.workspace.depthLimitLabel(n: snapshot.searchMaxDepth),
              ),
              tooltip: t.workspace.searchDepthTooltip(
                depths: _searchDepths.join(' / '),
                detail: t.workspace.searchDepthCostHint,
              ),
              // 停在默认档位时不着色：这一行只该在「你把它改离了默认」时跳出来。
              selected: snapshot.searchMaxDepth != _searchDefaultDepth,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _cycleSearchDepth(snapshot),
            ),
          ],
          // 只搜当前一层时零命中，用户不该靠猜才知道还能往下找：给一条明确出口。
          if (searching &&
              !snapshot.searchIncludeSubfolders &&
              snapshot.entries.isEmpty) ...[
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(t.workspace.searchSubdirs),
              tooltip: t.workspace.noHitThisLevel,
              selected: false,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _applySearchAction(
                (id) => fileManagerSetSearchIncludeSubfolders(
                  id: id,
                  enabled: true,
                ),
              ),
            ),
          ],
          if (status != null) ...[
            const SizedBox(width: 8),
            Text(
              status,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          // 结果模式下这一屏画的不是目录：给一条明确的原路返回，以及 NeoView 的
          // 「保存搜索到页签」—— 把这次搜索留在一个受保护的页签里反复看。
          if (snapshot.searchActive) ...[
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(t.workspace.backToFolder),
              tooltip: t.workspace.exitSearchToFolder,
              selected: false,
              visualDensity: VisualDensity.compact,
              onSelected: (_) =>
                  _applySearchAction((id) => fileManagerClearSearch(id: id)),
            ),
          ],
          if (FileManagerTagDictionaries.supported) ...[
            const SizedBox(width: 6),
            Builder(
              builder: (context) {
                final fresh =
                    _tagIndex != null && _tagIndexRoot == snapshot.activePath;
                final label = _tagIndexBuilding
                    ? '索引中…'
                    : fresh
                    ? '标签索引 · ${_tagIndex!.uniqueTags}'
                    : '标签索引';
                return FilterChip(
                  key: const ValueKey('file-manager-tag-index-toggle'),
                  label: Text(label),
                  tooltip: fresh
                      ? '已索引 ${_tagIndex!.indexedEntries}/${_tagIndex!.totalFiles} 项 · 点击展开/收起快速筛选'
                      : '为当前目录树建立标签索引，用于快速筛选标签',
                  selected: _tagIndexOpen,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _toggleTagIndexPanel(snapshot),
                );
              },
            ),
          ],
          if (snapshot.canSaveSearchTab) ...[
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(t.workspace.saveAsTab),
              tooltip: t.workspace.saveSearchAsTab,
              selected: false,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _applySearchAction(
                (id) => fileManagerSaveSearchAsTab(id: id),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 解析当前查询里的 `#tag` / `-#tag` 词元（与 Rust `search_query::parse` 同口径，
  /// 含空格的标签写作 `"#tag with space"` / `-"#tag with space"`）。
  ({
    List<({String raw, bool exclude, String token})> items,
    Set<String> included,
    Set<String> excluded,
    List<String> nonTagTokens,
  })
  _parseTagFilters(String query) {
    final items = <({String raw, bool exclude, String token})>[];
    final included = <String>{};
    final excluded = <String>{};
    final nonTagTokens = <String>[];
    var i = 0;
    while (i < query.length) {
      while (i < query.length && query[i].trim().isEmpty) {
        i++;
      }
      if (i >= query.length) break;
      final start = i;
      var exclude = false;
      if (query[i] == '-' &&
          i + 1 < query.length &&
          query[i + 1].trim().isNotEmpty) {
        exclude = true;
        i++;
      }
      final buf = StringBuffer();
      if (i < query.length && query[i] == '"') {
        i++;
        while (i < query.length && query[i] != '"') {
          buf.write(query[i]);
          i++;
        }
        if (i < query.length) i++;
      } else {
        while (i < query.length && query[i].trim().isNotEmpty) {
          buf.write(query[i]);
          i++;
        }
      }
      final rawToken = query.substring(start, i);
      final text = buf.toString().trim();
      if (text.startsWith('#') &&
          text.length >= 2 &&
          !text.startsWith('##')) {
        final tag = text.substring(1);
        final key = tag.toLowerCase();
        items.add((raw: tag, exclude: exclude, token: rawToken));
        if (exclude) {
          excluded.add(key);
        } else {
          included.add(key);
        }
      } else if (rawToken.isNotEmpty) {
        nonTagTokens.add(rawToken);
      }
    }
    return (
      items: items,
      included: included,
      excluded: excluded,
      nonTagTokens: nonTagTokens,
    );
  }

  String _formatTagFilterToken(String rawTag, {bool exclude = false}) {
    final prefix = exclude ? '-' : '';
    final quoted = rawTag.contains(RegExp(r'\s'));
    return quoted ? '$prefix"#$rawTag"' : '$prefix#$rawTag';
  }

  /// 点击或右键标签时，在当前搜索词里切换 `#tag` / `-#tag` 并立即刷新结果。
  void _toggleTagFilter(String rawTag, {bool exclude = false}) {
    final clean = rawTag.trim();
    if (clean.isEmpty) return;
    final parsed = _parseTagFilters(_searchController.text);
    final key = clean.toLowerCase();
    final alreadySame = exclude
        ? parsed.excluded.contains(key)
        : parsed.included.contains(key);
    final nextTokens = <String>[...parsed.nonTagTokens];
    for (final item in parsed.items) {
      if (item.raw.toLowerCase() == key) continue;
      nextTokens.add(item.token);
    }
    if (!alreadySame) {
      nextTokens.add(_formatTagFilterToken(clean, exclude: exclude));
    }
    final nextQuery = nextTokens.join(' ');
    _searchController.value = TextEditingValue(
      text: nextQuery,
      selection: TextSelection.collapsed(offset: nextQuery.length),
    );
    if (!_searchExpanded && nextQuery.isNotEmpty) {
      // ignore: invalid_use_of_protected_member
      setState(() => _searchExpanded = true);
    }
    unawaited(_searchInTab(nextQuery, commit: true));
  }

  void _clearTagFilters() {
    final parsed = _parseTagFilters(_searchController.text);
    final nextQuery = parsed.nonTagTokens.join(' ');
    _searchController.value = TextEditingValue(
      text: nextQuery,
      selection: TextSelection.collapsed(offset: nextQuery.length),
    );
    unawaited(_searchInTab(nextQuery, commit: nextQuery.isNotEmpty));
  }

  /// 活跃标签筛选条 + 当前目录高频标签快捷筛选条（零额外桥调用，直接聚合当前快照）。
  Widget? _buildTagFilterStrip(
    BuildContext context,
    FileManagerSnapshot snapshot,
  ) {
    final parsed = _parseTagFilters(snapshot.searchQuery);
    final counts = <String, ({FileManagerTag sample, int count})>{};
    for (final entry in snapshot.entries) {
      final tags = entry.tags;
      if (tags == null || tags.isEmpty) continue;
      final seen = <String>{};
      for (final tag in tags) {
        final key = tag.raw.toLowerCase();
        if (!seen.add(key)) continue;
        final prev = counts[key];
        counts[key] = (
          sample: prev?.sample ?? tag,
          count: (prev?.count ?? 0) + 1,
        );
      }
    }
    if (parsed.items.isEmpty && counts.isEmpty) return null;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final facets = counts.values.toList()
      ..sort((a, b) {
        final aKey = a.sample.raw.toLowerCase();
        final bKey = b.sample.raw.toLowerCase();
        final aActive =
            parsed.included.contains(aKey) || parsed.excluded.contains(aKey);
        final bActive =
            parsed.included.contains(bKey) || parsed.excluded.contains(bKey);
        if (aActive != bActive) return aActive ? -1 : 1;
        final groupCmp = FileTagGroup.of(
          a.sample.raw,
        ).index.compareTo(FileTagGroup.of(b.sample.raw).index);
        if (groupCmp != 0) return groupCmp;
        final countCmp = b.count.compareTo(a.count);
        if (countCmp != 0) return countCmp;
        return a.sample.raw.compareTo(b.sample.raw);
      });
    final topFacets = facets.take(16).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (parsed.items.isNotEmpty) ...[
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in parsed.items) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InputChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: item.exclude
                          ? scheme.errorContainer
                          : scheme.primaryContainer,
                      label: Text(
                        item.exclude ? '-#${item.raw}' : '#${item.raw}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: item.exclude
                              ? scheme.onErrorContainer
                              : scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () =>
                          _toggleTagFilter(item.raw, exclude: !item.exclude),
                      onDeleted: () =>
                          _toggleTagFilter(item.raw, exclude: item.exclude),
                    ),
                  ),
                ],
                if (parsed.items.length >= 2)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _clearTagFilters,
                    child: Text('清除标签', style: theme.textTheme.labelSmall),
                  ),
              ],
            ),
          ),
        ],
        if (topFacets.isNotEmpty) ...[
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final facet in topFacets) ...[
                  Builder(
                    builder: (context) {
                      final key = facet.sample.raw.toLowerCase();
                      final isIncluded = parsed.included.contains(key);
                      final isExcluded = parsed.excluded.contains(key);
                      final label = FileTagGroup.compactShort(facet.sample);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Tooltip(
                          message: '${facet.sample.raw} · 点击筛选 / 右键排除',
                          child: GestureDetector(
                            onSecondaryTap: () => _toggleTagFilter(
                              facet.sample.raw,
                              exclude: true,
                            ),
                            child: FilterChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              selected: isIncluded || isExcluded,
                              showCheckmark: false,
                              selectedColor: isExcluded
                                  ? scheme.errorContainer
                                  : scheme.primaryContainer,
                              label: Text(
                                '${isExcluded ? '-' : ''}$label · ${facet.count}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isExcluded
                                      ? scheme.onErrorContainer
                                      : isIncluded
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurface,
                                ),
                              ),
                              onSelected: (_) =>
                                  _toggleTagFilter(facet.sample.raw),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _toggleTagIndexPanel(FileManagerSnapshot snapshot) {
    final nextOpen = !_tagIndexOpen;
    // ignore: invalid_use_of_protected_member
    setState(() {
      _tagIndexOpen = nextOpen;
      if (_tagIndexRoot != snapshot.activePath) {
        _tagIndex = null;
        _tagIndexGroup = null;
        _tagIndexQuery = '';
        _tagIndexSearchController.clear();
      }
    });
    if (nextOpen &&
        (_tagIndex == null || _tagIndexRoot != snapshot.activePath) &&
        !_tagIndexBuilding) {
      unawaited(_buildTagIndex(snapshot));
    }
  }

  Future<void> _buildTagIndex(
    FileManagerSnapshot snapshot, {
    bool force = false,
  }) async {
    if (!FileManagerTagDictionaries.supported || _disposed) return;
    final root = snapshot.activePath;
    if (root.isEmpty) return;
    final serial = ++_tagIndexSerial;
    // ignore: invalid_use_of_protected_member
    setState(() {
      _tagIndexBuilding = true;
      _tagIndexRoot = root;
    });
    try {
      final summary = await fileManagerBuildTagIndex(
        root: root,
        maxDepth: snapshot.searchMaxDepth,
        force: force,
      );
      if (!mounted || serial != _tagIndexSerial) return;
      final filtered = _tagIndexQuery.trim().isEmpty
          ? summary
          : await fileManagerQueryTagIndex(
              root: root,
              query: _tagIndexQuery.trim(),
              limit: 160,
            );
      if (!mounted || serial != _tagIndexSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _tagIndexBuilding = false;
        _tagIndexRoot = root;
        _tagIndex = filtered;
      });
    } catch (error) {
      if (!mounted || serial != _tagIndexSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _tagIndexBuilding = false);
      _showError(error);
    }
  }

  Future<void> _queryTagIndex(
    FileManagerSnapshot snapshot,
    String query,
  ) async {
    final root = snapshot.activePath;
    // ignore: invalid_use_of_protected_member
    setState(() => _tagIndexQuery = query);
    if (!FileManagerTagDictionaries.supported ||
        _disposed ||
        _tagIndexRoot != root) {
      return;
    }
    final serial = ++_tagIndexSerial;
    try {
      final summary = await fileManagerQueryTagIndex(
        root: root,
        query: query.trim(),
        limit: 160,
      );
      if (!mounted || serial != _tagIndexSerial) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _tagIndex = summary);
    } catch (_) {
      // 查询失败时保持当前列表，不打断输入。
    }
  }

  Widget _buildTagIndexPanel(
    BuildContext context,
    FileManagerSnapshot snapshot,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final parsed = _parseTagFilters(snapshot.searchQuery);
    final fresh = _tagIndex != null && _tagIndexRoot == snapshot.activePath;
    final summary = fresh ? _tagIndex : null;
    final allFacets = summary?.facets ?? const <FileManagerTagFacet>[];
    final availableGroups = <FileTagGroup>{
      for (final facet in allFacets) FileTagGroup.of(facet.raw),
    };
    final activeGroup =
        _tagIndexGroup != null && availableGroups.contains(_tagIndexGroup)
        ? _tagIndexGroup
        : null;
    final facets = activeGroup == null
        ? allFacets
        : allFacets
              .where((f) => FileTagGroup.of(f.raw) == activeGroup)
              .toList(growable: false);

    return Container(
      key: const ValueKey('file-manager-tag-index-panel'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: TextField(
                    controller: _tagIndexSearchController,
                    style: theme.textTheme.bodySmall,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      hintText: '搜索索引标签（原文 / 译文）…',
                      prefixIcon: const GlyphIcon(AppGlyphs.search, size: 15),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      suffixIcon: _tagIndexQuery.isEmpty
                          ? null
                          : IconButton(
                              iconSize: 15,
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _tagIndexSearchController.clear();
                                unawaited(_queryTagIndex(snapshot, ''));
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                    onChanged: (v) => unawaited(_queryTagIndex(snapshot, v)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (summary != null)
                Text(
                  [
                    '${summary.indexedEntries}/${summary.totalFiles} 项 · ${summary.uniqueTags} 标签',
                    if (summary.source == 'tsi') 'tsi.json',
                    if (summary.hasFulltext) '含全文',
                  ].join(' · '),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              IconButton(
                tooltip: '重建目录标签索引并同步 .ts/tsi.json',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: _tagIndexBuilding
                    ? null
                    : () => unawaited(_buildTagIndex(snapshot, force: true)),
                icon: _tagIndexBuilding
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const GlyphIcon(AppGlyphs.reset, size: 16),
              ),
            ],
          ),
          if (availableGroups.length > 1) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('全部 (${allFacets.length})'),
                      selected: activeGroup == null,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) {
                        // ignore: invalid_use_of_protected_member
                        setState(() => _tagIndexGroup = null);
                      },
                    ),
                  ),
                  for (final group in FileTagGroup.values)
                    if (availableGroups.contains(group))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(group.label),
                          selected: activeGroup == group,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) {
                            // ignore: invalid_use_of_protected_member
                            setState(
                              () => _tagIndexGroup = activeGroup == group
                                  ? null
                                  : group,
                            );
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (_tagIndexBuilding && summary == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: M3ELoadingIndicator(size: 24)),
            )
          else if (facets.isEmpty)
            Text(
              _tagIndexQuery.trim().isNotEmpty
                  ? '索引中没有匹配的标签'
                  : '当前目录树（${snapshot.searchMaxDepth} 层内）暂无标签',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final facet in facets)
                      Builder(
                        builder: (context) {
                          final key = facet.raw.toLowerCase();
                          final isIncluded = parsed.included.contains(key);
                          final isExcluded = parsed.excluded.contains(key);
                          final label = facet.short != facet.raw
                              ? facet.short
                              : (() {
                                  final idx = facet.raw.lastIndexOf(':');
                                  return idx > 0 && idx + 1 < facet.raw.length
                                      ? facet.raw
                                            .substring(idx + 1)
                                            .replaceAll('_', ' ')
                                      : facet.raw;
                                })();
                          return Tooltip(
                            message:
                                '${facet.raw}（${facet.count} 项）· 左键筛选 / 右键排除',
                            child: GestureDetector(
                              onSecondaryTap: () =>
                                  _toggleTagFilter(facet.raw, exclude: true),
                              child: FilterChip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                selected: isIncluded || isExcluded,
                                showCheckmark: false,
                                selectedColor: isExcluded
                                    ? scheme.errorContainer
                                    : scheme.primaryContainer,
                                label: Text(
                                  '${isExcluded ? '-' : ''}$label · ${facet.count}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: isExcluded
                                        ? scheme.onErrorContainer
                                        : isIncluded
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurface,
                                  ),
                                ),
                                onSelected: (_) => _toggleTagFilter(facet.raw),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
