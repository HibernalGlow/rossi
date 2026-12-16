part of '../global_setting.dart';

/// The process-wide settings owner exposed to the legacy Bloc compatibility
/// layer. Standalone Cubits and embedded reader profiles remain self-contained.
abstract interface class GlobalSettingCubitDelegate {
  GlobalSettingCubit get cubit;
  GlobalSettingState get state;
  GlobalSettingState get defaults;

  void addListener(void Function() listener);
  void removeListener(void Function() listener);
  Future<void> initBox();
  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  );
  Future<void> persistAndEmit(
    GlobalSettingState state, {
    bool forceWrite = false,
  });
  Future<void> applySyncedState(GlobalSettingState state);
  void adoptRestoredState(GlobalSettingState state);
  Future<void> waitForSettingsWrites();
}

class GlobalSettingCubit extends Cubit<GlobalSettingState> {
  // 构造函数，传入由 freezed 生成的默认 state
  GlobalSettingCubit() : this._(const GlobalSettingState());
  GlobalSettingCubit._withState(GlobalSettingState initialState)
    : this._(initialState);

  GlobalSettingCubit._(super.initialState, [this._delegate]) {
    _delegate?.addListener(_onStoreChanged);
  }

  /// Legacy Bloc adapter over the Riverpod-owned process settings store.
  GlobalSettingCubit.forStoreAdapter(
    GlobalSettingCubitDelegate delegate,
    GlobalSettingState initialState,
  ) : this._(initialState, delegate);

  final GlobalSettingCubitDelegate? _delegate;

  void _onStoreChanged() {
    final delegate = _delegate;
    if (delegate != null && !isClosed && state != delegate.state) {
      emit(delegate.state);
    }
  }

  /// Copy only the reader defaults and operation bindings, never app settings.
  /// An explicit transfer also retries a previously failed write of this value.
  Future<void> copyReaderSettingsFrom(GlobalSettingCubit source) =>
      _persistAndEmit(
        _withReaderSettings(state, source.state),
        forceWrite: true,
      );

  static GlobalSettingState _withReaderSettings(
    GlobalSettingState base,
    GlobalSettingState reader,
  ) => base.copyWith(
    readSetting: reader.readSetting,
    operationBindingSetting: reader.operationBindingSetting,
  );

  // 用于获取 freezed 中定义的默认值的便捷实例
  static const _defaults = GlobalSettingState();

  Future<void> _pendingSettingsWrite = Future<void>.value();

  Future<void> waitForSettingsWrites() =>
      _delegate?.waitForSettingsWrites() ?? _pendingSettingsWrite;

  Future<void> initBox() async {
    final delegate = _delegate;
    if (delegate != null) {
      await delegate.initBox();
      return;
    }
    // 收藏 tag 的自动别名要靠 EhTagTranslation 表；不 await —— 加载失败或
    // 没加载完都只是退回「只有登记别名」，不该拖住设置的首帧。
    TagTranslation.ensureLoaded();
    final userSetting = await database.userSettings.getOrCreate();
    final migrated = migrateOperationBindingsInSettings(
      userSetting.globalSetting,
    );
    final persisted = _hydrateUpdatedAt(migrated);
    _globalSettingState = persisted;
    _applyLayoutOverflowGuard(persisted);
    _syncRuntimeFlags(persisted);
    emit(persisted);
    if (!identical(userSetting.globalSetting, migrated) ||
        !mapEquals(
          persisted.settingUpdatedAt,
          userSetting.globalSetting.settingUpdatedAt,
        )) {
      _enqueueSettingsWrite(persisted);
    }
  }

  GlobalSettingState get defaults => _delegate?.defaults ?? _defaults;

  void updateALl(GlobalSettingState state) {
    unawaited(_persistAndEmit(state));
  }

  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  ) {
    final newState = updates(state);
    unawaited(_persistAndEmit(newState));
  }

  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(readSetting: updates(current.readSetting)),
    );
  }

  void updateSyncSetting(
    SyncSettingState Function(SyncSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(syncSetting: updates(current.syncSetting)),
    );
  }

  void updateCacheSetting(
    CacheSettingState Function(CacheSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(cacheSetting: updates(current.cacheSetting)),
    );
  }

  void updateBookshelfSetting(
    BookshelfSettingState Function(BookshelfSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(bookshelfSetting: updates(current.bookshelfSetting)),
    );
  }

  void updateToastSetting(
    ToastSettingState Function(ToastSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(toastSetting: updates(current.toastSetting)),
    );
  }

  void updateSwitchToastSetting(
    SwitchToastSettingState Function(SwitchToastSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        switchToastSetting: updates(current.switchToastSetting),
      ),
    );
  }

  void updateNotifySetting(
    NotifySettingState Function(NotifySettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(notifySetting: updates(current.notifySetting)),
    );
  }

  /// 改导航栏偏好（侧栏 / Dock 开关、阈值、两支各自的条目清单）。
  ///
  /// 走一个具名入口而不是让调用方自己 `copyWith`：导航栏那两处（布局分支与
  /// 弹窗）都要写它，收在一处省得将来加字段时漏改一边。
  void updateNavigationSetting(
    NavigationSettingState Function(NavigationSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        navigationSetting: updates(current.navigationSetting),
      ),
    );
  }

  /// 改右键菜单偏好（排序 / 显隐 / pin / 顶部图标条）。
  ///
  /// 与 [updateNavigationSetting] 同构：菜单自定义弹窗与设置页两处都要写它，
  /// 收在一个具名入口里，将来加字段不会漏改一边。
  void updateContextMenuSetting(
    ContextMenuSettingState Function(ContextMenuSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        contextMenuSetting: updates(current.contextMenuSetting),
      ),
    );
  }

  void updateComicCardSetting(
    ComicCardSettingState Function(ComicCardSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(comicCardSetting: updates(current.comicCardSetting)),
    );
  }

  void updateFileManagerSetting(
    FileManagerSettingState Function(FileManagerSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        fileManagerSetting: updates(current.fileManagerSetting),
      ),
    );
  }

  void updateDiscoverSetting(
    DiscoverSettingState Function(DiscoverSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(discoverSetting: updates(current.discoverSetting)),
    );
  }

  void updateOperationBindingSetting(
    OperationBindingSettingState Function(OperationBindingSettingState current)
    updates,
  ) {
    updateState(
      (current) => current.copyWith(
        operationBindingSetting: updates(current.operationBindingSetting),
      ),
    );
  }

  void updateFavoriteArtistSetting(
    FavoriteArtistSettingState Function(FavoriteArtistSettingState current)
    updates,
  ) {
    updateState(
      (current) => current.copyWith(
        favoriteArtistSetting: updates(current.favoriteArtistSetting),
      ),
    );
  }

  void addFavoriteArtist(String artist) {
    final trimmed = artist.trim();
    if (trimmed.isEmpty) return;
    updateFavoriteArtistSetting((current) {
      // 去重口径与匹配同一个（剥括号 + 小写），否则 `[X]` 与 `X` 会存成两条，
      // 列表里看着重复、徽标却只亮一次。
      final key = FavoriteArtistMatcher.normalizeArtist(trimmed);
      if (current.artists.any(
        (a) => FavoriteArtistMatcher.normalizeArtist(a) == key,
      )) {
        return current;
      }
      return current.copyWith(artists: [...current.artists, trimmed]);
    });
  }

  void removeFavoriteArtist(String artist) {
    final key = FavoriteArtistMatcher.normalizeArtist(artist);
    updateFavoriteArtistSetting((current) {
      return current.copyWith(
        artists: current.artists
            .where((a) => FavoriteArtistMatcher.normalizeArtist(a) != key)
            .toList(),
      );
    });
  }

  void setFavoriteArtists(List<String> artists) {
    final seen = <String>{};
    final unique = <String>[];
    for (final a in artists) {
      final t = a.trim();
      final key = FavoriteArtistMatcher.normalizeArtist(t);
      if (t.isNotEmpty && key.isNotEmpty && seen.add(key)) {
        unique.add(t);
      }
    }
    updateFavoriteArtistSetting((current) => current.copyWith(artists: unique));
  }

  void toggleHighlightFavoriteArtists(bool enabled) {
    updateFavoriteArtistSetting(
      (current) => current.copyWith(highlightEnabled: enabled),
    );
  }

  void setFavoriteArtistCircleMode(FavoriteArtistCircleMode mode) {
    updateFavoriteArtistSetting(
      (current) => current.copyWith(circleMode: mode),
    );
  }

  void updateFavoriteTagSetting(
    FavoriteTagSettingState Function(FavoriteTagSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        favoriteTagSetting: updates(current.favoriteTagSetting),
      ),
    );
  }

  /// 收藏一个 tag。[raw] 与已有条目的本名或别名归一化后相同时不重复添加。
  ///
  /// 详情页胶囊长按与设置页输入框都走这里，所以「长按第二次不该出现两条同名」。
  void addFavoriteTag(String raw) {
    final name = raw.trim();
    final key = TagText.normalize(name);
    if (key.isEmpty) return;
    updateFavoriteTagSetting((current) {
      if (_indexOfFavoriteTag(current.tags, key) != null) return current;
      return current.copyWith(
        tags: [
          ...current.tags,
          FavoriteTag(name: name),
        ],
      );
    });
  }

  /// 取消收藏：[raw] 对上某条的本名或任一别名，就删掉那一条。
  void removeFavoriteTag(String raw) {
    final key = TagText.normalize(raw);
    if (key.isEmpty) return;
    updateFavoriteTagSetting((current) {
      final index = _indexOfFavoriteTag(current.tags, key);
      if (index == null) return current;
      final next = [...current.tags]..removeAt(index);
      return current.copyWith(tags: next);
    });
  }

  /// 整表替换（批量导入、清空、编辑别名后回写都走这里）。
  void setFavoriteTags(List<FavoriteTag> tags) {
    updateFavoriteTagSetting(
      (current) => current.copyWith(tags: _dedupeFavoriteTags(tags)),
    );
  }

  /// 给某条收藏加一个别名。[raw] 定位条目（本名或别名均可）。
  void addFavoriteTagAlias(String raw, String alias) {
    final key = TagText.normalize(raw);
    final aliasText = alias.trim();
    if (key.isEmpty || aliasText.isEmpty) return;
    updateFavoriteTagSetting((current) {
      final index = _indexOfFavoriteTag(current.tags, key);
      if (index == null) return current;
      final tag = current.tags[index];
      final nameKey = TagText.normalize(tag.name);
      final aliasKey = TagText.normalize(aliasText);
      // 与本名同形的别名是噪声（归一化后本来就等价），与别的条目撞号则会把
      // 两条收藏并成一个命中，两处都要挡掉。
      if (aliasKey.isEmpty || aliasKey == nameKey) return current;
      if (aliasKey != key &&
          _indexOfFavoriteTag(current.tags, aliasKey) != null) {
        return current;
      }
      final cleaned = _cleanTagAliases([
        ...tag.aliases,
        aliasText,
      ], nameKey: nameKey);
      final next = [...current.tags];
      next[index] = tag.copyWith(aliases: cleaned);
      return current.copyWith(tags: next);
    });
  }

  void removeFavoriteTagAlias(String raw, String alias) {
    final key = TagText.normalize(raw);
    final aliasKey = TagText.normalize(alias);
    if (key.isEmpty || aliasKey.isEmpty) return;
    updateFavoriteTagSetting((current) {
      final index = _indexOfFavoriteTag(current.tags, key);
      if (index == null) return current;
      final tag = current.tags[index];
      final next = [...current.tags];
      next[index] = tag.copyWith(
        aliases: tag.aliases
            .where((a) => TagText.normalize(a) != aliasKey)
            .toList(),
      );
      return current.copyWith(tags: next);
    });
  }

  void toggleHighlightFavoriteTags(bool enabled) {
    updateFavoriteTagSetting(
      (current) => current.copyWith(highlightEnabled: enabled),
    );
  }

  void updateEInkSetting(
    EInkSettingState Function(EInkSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(eInkSetting: updates(current.eInkSetting)),
    );
  }

  void updateComicDetailSetting(
    ComicDetailSettingState Function(ComicDetailSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        comicDetailSetting: updates(current.comicDetailSetting),
      ),
    );
  }

  /// 设置远程下载服务地址。
  ///
  /// 写入前统一规范化（补协议、去尾部斜杠）；无法解析的输入存空串，
  /// 等同于「未配置服务器」。
  void updateServerUrl(String value) {
    final normalized = normalizeServerUrl(value);
    updateState((current) => current.copyWith(serverUrl: normalized));
  }

  /// 设置下载落盘目标（本地 / 服务器）。
  void updateDownloadTargetMode(DownloadTargetMode mode) {
    updateState((current) => current.copyWith(downloadTargetMode: mode));
  }

  /// 设置应用显示语言。
  ///
  /// [locale] 为目标 Flutter Locale；[followsSystem] 为 true 时表示跟随系统。
  /// 该方法会自动持久化、切换 slang 当前 locale，并同步 Rust 侧错误消息语言。
  /// 如果 [locale] 无法匹配到已支持的语言，则回退到英文。
  Future<void> setLocale(Locale locale, {bool followsSystem = false}) async {
    final appLocale = I18nHelper.toAppLocale(locale) ?? AppLocale.enUs;

    await LocaleSettings.setLocale(appLocale);
    I18nHelper.setRustErrorLanguage(appLocale);

    updateState(
      (current) => current.copyWith(
        locale: I18nHelper.toFlutterLocale(appLocale),
        localeFollowsSystem: followsSystem,
      ),
    );
  }

  /// 根据系统 locale 设置应用语言。
  /// 无法匹配时由 [setLocale] 自动回退到英文。
  Future<void> setSystemLocale(Locale systemLocale) async {
    await setLocale(systemLocale, followsSystem: true);
  }

  void updateWebDavSetting(
    WebDavSettingState Function(WebDavSettingState current) updates,
  ) {
    updateSyncSetting(
      (current) =>
          current.copyWith(webdavSetting: updates(current.webdavSetting)),
    );
  }

  void resetState(
    GlobalSettingState Function(
      GlobalSettingState current,
      GlobalSettingState defaults,
    )
    updates,
  ) {
    final newState = updates(state, defaults);
    unawaited(_persistAndEmit(newState));
  }

  Future<void> _persistAndEmit(
    GlobalSettingState newState, {
    bool forceWrite = false,
  }) {
    final delegate = _delegate;
    if (delegate != null) {
      return delegate.persistAndEmit(newState, forceWrite: forceWrite);
    }
    final incoming =
        newState.operationBindingSetting.bindingsJson ==
            state.operationBindingSetting.bindingsJson
        ? newState
        : migrateOperationBindingsInSettings(newState, fallback: state);
    final normalizedState = _preserveCompatibleVersion(incoming, state);
    _syncRuntimeFlags(normalizedState);
    if (_withoutSyncMetadata(normalizedState) == _withoutSyncMetadata(state)) {
      return forceWrite ? _enqueueSettingsWrite(state) : Future<void>.value();
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final updatedTimestamps = updateSettingUpdatedAt(
      previous: state.toJson(),
      next: normalizedState.toJson(),
      current: state.settingUpdatedAt,
      now: nowMs,
    );
    final persistedState = normalizedState.copyWith(
      settingUpdatedAt: hydrateSettingUpdatedAt(
        stateJson: normalizedState.toJson(),
        current: updatedTimestamps,
        baseline: normalizedState.syncSetting.settingsSyncTime,
      ),
      syncSetting: normalizedState.syncSetting.copyWith(
        settingsSyncTime: nowMs,
      ),
    );
    _globalSettingState = persistedState;
    final write = _enqueueSettingsWrite(persistedState);
    _applyLayoutOverflowGuard(persistedState);
    emit(persistedState);
    return write;
  }

  Future<void> applySyncedState(GlobalSettingState value) async {
    final delegate = _delegate;
    if (delegate != null) {
      await delegate.applySyncedState(value);
      return;
    }
    final normalized = _hydrateUpdatedAt(
      _preserveCompatibleVersion(
        migrateOperationBindingsInSettings(value, fallback: state),
        state,
      ),
    );
    await _enqueueSettingsWrite(normalized);
    if (isClosed) return;
    _globalSettingState = normalized;
    _syncRuntimeFlags(normalized);
    _applyLayoutOverflowGuard(normalized);
    emit(normalized);
  }

  /// 把「黄黑溢出斜纹」开关同步到全局标志上。
  ///
  /// 绘制路径每帧都要读它，不能去查数据库（`initBox` / `_persistAndEmit` /
  /// `applySyncedState` 三条 emit 路径都得过一遍，否则云同步回来的值不生效）。
  void _applyLayoutOverflowGuard(GlobalSettingState state) {
    setLayoutOverflowStripesEnabled(enabled: state.showLayoutOverflowStripes);
  }

  /// 备份导入：数据库已由导入 worker 按原始 JSON 写好，这里只替换内存状态。
  void adoptRestoredState(GlobalSettingState value) {
    final delegate = _delegate;
    if (delegate != null) {
      delegate.adoptRestoredState(value);
      return;
    }
    _applyLayoutOverflowGuard(value);
    _syncRuntimeFlags(value);
    _globalSettingState = value;
    emit(value);
  }

  GlobalSettingState _hydrateUpdatedAt(GlobalSettingState value) {
    final hydrated = hydrateSettingUpdatedAt(
      stateJson: value.toJson(),
      current: value.settingUpdatedAt,
      baseline: value.syncSetting.settingsSyncTime,
    );
    if (mapEquals(hydrated, value.settingUpdatedAt)) {
      return value;
    }
    return value.copyWith(settingUpdatedAt: hydrated);
  }

  void _syncRuntimeFlags(GlobalSettingState value) {
    eInkInstantRoutes = value.eInkSetting.shouldRemoveRouteTransition;
    activeMotionLevel = eInkInstantRoutes ? MotionLevel.off : value.motionLevel;
    activeExpressiveShapeStyle = value.expressiveShapeStyle;
  }

  GlobalSettingState _preserveCompatibleVersion(
    GlobalSettingState incoming,
    GlobalSettingState fallback,
  ) {
    if (incoming.compatibleVersion.trim().isNotEmpty) {
      return incoming;
    }
    final preserved = fallback.compatibleVersion.trim();
    if (preserved.isEmpty) {
      return incoming;
    }
    return incoming.copyWith(compatibleVersion: preserved);
  }

  GlobalSettingState _withoutSyncMetadata(GlobalSettingState value) {
    return value.copyWith(
      settingUpdatedAt: const <String, int>{},
      syncSetting: value.syncSetting.copyWith(settingsSyncTime: 0),
    );
  }

  Future<void> _enqueueSettingsWrite(GlobalSettingState state) {
    final write = _pendingSettingsWrite.then(
      (_) => _persistGlobalSetting(state),
    );
    _pendingSettingsWrite = write.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        logger.e(
          'Persist Rossi settings failed',
          error: error,
          stackTrace: stack,
        );
      },
    );
    return write;
  }

  Future<void> _persistGlobalSetting(GlobalSettingState state) async {
    // 数据库还没打开时（启动早期、纯内存测试）只保留进程内快照。
    if (databaseOrNull == null) return;
    final userSetting = await database.userSettings.get();
    if (userSetting == null) return;
    var toSave = state;
    final existingVersion = userSetting.globalSetting.compatibleVersion.trim();
    if (toSave.compatibleVersion.trim().isEmpty && existingVersion.isNotEmpty) {
      toSave = toSave.copyWith(compatibleVersion: existingVersion);
    }
    userSetting.globalSetting = toSave;
    await database.userSettings.put(userSetting);
  }

  @override
  Future<void> close() async {
    _delegate?.removeListener(_onStoreChanged);
    await super.close();
    if (_delegate != null) await _delegate.waitForSettingsWrites();
  }
}
