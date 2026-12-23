part of '../sync_service.dart';

/// Returns false if nothing ran (unconfigured, disabled, or Freya lock busy).
Future<bool> autoSync(
  GlobalSettingState state, {
  GlobalSettingCubit? globalSettingCubit,
  ComicFollowCubit? comicFollowCubit,
  bool requireAutoEnabled = false,
}) async {
  var ran = false;
  final acquired = await _runWithSyncState(state, globalSettingCubit, (
    current,
    lease,
  ) async {
    if (requireAutoEnabled && current.syncSetting.autoSync == false) return;
    final adapter = createSyncAdapter(current);
    if (adapter == null) return;
    final appliedRemoteComicData = await runComicSync(
      adapter,
      passphrase: current.syncSetting.encryptionKey,
    );
    if (appliedRemoteComicData) {
      eventBus.fire(const NoticeComicDataChanged());
    }
    await comicFollowCubit?.loadFromDatabase();
    if (current.syncSetting.syncSettings || current.syncSetting.syncPlugins) {
      await _syncSettings(
        adapter,
        globalSettingCubit: globalSettingCubit,
        currentGlobalSetting: current,
        lease: lease,
      );
    }
    ran = true;
  });
  return acquired && ran;
}

/// 手动上传：漫画数据按本机覆盖云端；设置／插件逐项合并后上传。
Future<void> manualUploadToCloud({
  required GlobalSettingState state,
  GlobalSettingCubit? globalSettingCubit,
  ComicFollowCubit? comicFollowCubit,
  bool forceOverwrite = false,
}) async {
  final acquired = await _runWithSyncState(state, globalSettingCubit, (
    current,
    lease,
  ) async {
    final adapter = _requireSyncAdapter(current);
    final passphrase = current.syncSetting.encryptionKey;
    final includeSettings =
        current.syncSetting.syncSettings || current.syncSetting.syncPlugins;
    if (!forceOverwrite) {
      await ComicSyncCore.verifyRemoteComicDecryptable(
        adapter,
        passphrase: passphrase,
      );
      if (includeSettings) {
        await _verifyRemoteSettingsDecryptable(adapter, passphrase: passphrase);
      }
    }
    await uploadComicData(adapter, passphrase: passphrase);
    if (includeSettings) {
      await _syncSettings(
        adapter,
        globalSettingCubit: globalSettingCubit,
        currentGlobalSetting: current,
        overwriteRemote: forceOverwrite,
        lease: lease,
      );
    }
    await comicFollowCubit?.loadFromDatabase();
  });
  if (!acquired) throw const FreyaSyncBusy();
}

/// 手动下载：漫画数据合并到本机，设置／插件按逐项同步逻辑应用较新值。
/// 返回云端是否有可用的漫画数据被合并；`false` 表示云端还没有上传过漫画。
Future<bool> manualDownloadFromCloud({
  required GlobalSettingState state,
  GlobalSettingCubit? globalSettingCubit,
  ComicFollowCubit? comicFollowCubit,
}) async {
  var appliedComicData = false;
  final acquired = await _runWithSyncState(state, globalSettingCubit, (
    current,
    lease,
  ) async {
    final adapter = _requireSyncAdapter(current);
    appliedComicData = await downloadComicData(
      adapter,
      passphrase: current.syncSetting.encryptionKey,
    );
    if (appliedComicData) {
      eventBus.fire(const NoticeComicDataChanged());
    }
    if (current.syncSetting.syncSettings || current.syncSetting.syncPlugins) {
      await _syncSettings(
        adapter,
        globalSettingCubit: globalSettingCubit,
        currentGlobalSetting: current,
        uploadMerged: false,
        cleanupRemote: false,
        lease: lease,
      );
    }
    await comicFollowCubit?.loadFromDatabase();
  });
  if (!acquired) throw const FreyaSyncBusy();
  return appliedComicData;
}

ComicSyncRemoteAdapter _requireSyncAdapter(GlobalSettingState state) {
  final adapter = createSyncAdapter(state);
  if (adapter == null) {
    throw StateError('未配置同步服务，请先选择并配置 WebDAV 或 S3');
  }
  return adapter;
}

Future<bool> _runWithSyncState(
  GlobalSettingState provided,
  GlobalSettingCubit? cubit,
  Future<void> Function(GlobalSettingState, FreyaSyncLease?) body,
) async {
  final root = await activeFreyaRossiConfigRoot();
  return runWithFreyaSyncLease(root, (lease) async {
    // Refresh after acquiring the lease so a process that launched earlier
    // does not start with another process's stale credentials or options.
    if (lease == null) {
      await body(provided, null);
      return;
    }
    await cubit?.waitForSettingsWrites();
    final saved = await database.userSettings.get();
    if (saved == null) throw StateError('Freya Rossi settings are missing');
    await body(saved.globalSetting, lease);
  });
}
