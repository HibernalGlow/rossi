import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/network/sync/comic_sync_core.dart';
import 'package:zephyr/network/sync/sync_service.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/util/event/event.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/toast.dart';

/// 自定义同步密钥的最小长度；空串仍表示使用默认密钥。
const int _syncKeyMinLength = 8;

@RoutePage()
class SyncSettingPage extends ConsumerStatefulWidget {
  const SyncSettingPage({super.key});

  @override
  ConsumerState<SyncSettingPage> createState() => _SyncSettingPageState();
}

class _SyncSettingPageState extends ConsumerState<SyncSettingPage> {
  bool _uploading = false;
  bool _downloading = false;

  /// C/S 模式下的服务端同步状态（`GET /api/v1/sync/status`）。
  ServerSyncStatus? _serverStatus;
  String? _serverStatusError;
  bool _serverBusy = false;
  bool _serverTesting = false;

  @override
  void initState() {
    super.initState();
    // 完整 C/S 模式：同步在服务端执行，这里只读状态并触发动作。
    if (AppClientModeStore.isServerMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadServerStatus();
      });
    }
  }

  /// 拉取服务端同步状态；失败时保留上一次的值并把错误记下来。
  Future<void> _loadServerStatus() async {
    final client = ServerSession.instance.client;
    if (client == null) {
      if (mounted) {
        setState(() => _serverStatusError = t.settings.syncServerNotConfigured);
      }
      return;
    }
    try {
      final status = await client.getSyncStatus();
      if (!mounted) return;
      setState(() {
        _serverStatus = status;
        _serverStatusError = null;
      });
    } catch (e, s) {
      logger.w(e, stackTrace: s);
      if (!mounted) return;
      setState(() => _serverStatusError = e.toString());
    }
  }

  /// 服务端同步成功后刷新客户端缓存（追更、插件、全局设置）。
  ///
  /// 三个全局状态都在任何 `await` 之前同步取出，避免跨异步缺口使用 `context`。
  Future<void> _refreshAfterServerSync() async {
    if (!mounted) return;
    final comicFollowNotifier = ref.read(comicFollowNotifierProvider.notifier);
    final searchSubscriptionNotifier = ref.read(
      searchSubscriptionNotifierProvider.notifier,
    );
    final pluginRegistryNotifier = ref.read(pluginRegistryProvider.notifier);
    final globalSettingNotifier = ref.read(
      globalSettingNotifierProvider.notifier,
    );
    try {
      await comicFollowNotifier.loadFromDatabase();
    } catch (e, s) {
      logger.w('刷新追更列表失败', error: e, stackTrace: s);
    }
    try {
      await searchSubscriptionNotifier.loadFromDatabase();
    } catch (e, s) {
      logger.w('刷新搜索订阅列表失败', error: e, stackTrace: s);
    }
    try {
      await pluginRegistryNotifier.refresh();
    } catch (e, s) {
      logger.w('刷新插件注册表失败', error: e, stackTrace: s);
    }
    try {
      await globalSettingNotifier.initBox();
    } catch (e, s) {
      logger.w('刷新全局设置失败', error: e, stackTrace: s);
    }
    eventBus.fire(const NoticeComicDataChanged());
  }

  /// 在服务端执行一次同步。
  Future<void> _runServerSync(String mode) async {
    final client = ServerSession.instance.client;
    if (client == null) {
      showErrorToast(t.settings.syncServerNotConfigured);
      return;
    }
    final state = ref.read(globalSettingNotifierProvider);
    setState(() {
      _uploading =
          mode == ServerSyncMode.upload || mode == ServerSyncMode.forceUpload;
      _downloading = mode == ServerSyncMode.download;
      _serverBusy = true;
    });
    // 解密失败后要给用户「强制覆盖」的出口，但不能再弹一次（forceUpload 时）。
    var decryptionFailed = false;
    try {
      await client.runServerSync(
        mode: mode,
        syncSettings: state.syncSetting.syncSettings,
        syncPlugins: state.syncSetting.syncPlugins,
      );
      await _loadServerStatus();
      await _refreshAfterServerSync();
      if (!mounted) return;
      switch (mode) {
        case ServerSyncMode.upload:
          showSuccessToast(t.settings.manualUploadSuccess);
        case ServerSyncMode.forceUpload:
          showSuccessToast(t.settings.syncForceUploadSuccess);
        case ServerSyncMode.download:
          showSuccessToast(t.settings.manualDownloadSuccess);
        default:
          showSuccessToast(t.settings.syncServerSyncSuccess);
      }
    } on ServerSyncException catch (e, st) {
      logger.e(e, stackTrace: st);
      if (!mounted) return;
      if (e.isDecryptionFailure) {
        decryptionFailed = true;
        showErrorToast(
          t.settings.syncKeyErrorCannotDecrypt,
          title: t.settings.syncKeyErrorTitle,
        );
      } else if (e.isAlreadyRunning) {
        showErrorToast(t.settings.syncServerBusy);
      } else if (e.isNotConfigured) {
        showErrorToast(t.settings.syncServerNotConfigured);
      } else {
        showErrorToast('${t.settings.manualSyncFailed}: ${e.message}');
      }
    } catch (e, st) {
      logger.e(e, stackTrace: st);
      if (mounted) {
        showErrorToast('${t.settings.manualSyncFailed}: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _downloading = false;
          _serverBusy = false;
        });
      }
    }

    // 云端数据可能是别的密钥写的：问一次是否以本机为准强制覆盖上传。
    if (!decryptionFailed || mode == ServerSyncMode.forceUpload || !mounted) {
      return;
    }
    final confirmed = await _confirmOverwriteCloud();
    if (confirmed == true && mounted) {
      await _runServerSync(ServerSyncMode.forceUpload);
    }
  }

  /// 强制覆盖上传前确认（云端可能是别的密钥写的）。
  Future<void> _confirmForceUpload() async {
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.settings.syncForceUpload,
      icon: Icons.warning_amber_rounded,
      tone: CalmTone.warning,
      bodyBuilder: (dialogContext) => Text(
        t.settings.syncKeyOverwriteConfirm,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.bodyCompact,
          color: dialogContext.calm.text2,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.settings.syncKeyContinueUpload,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true && mounted) {
      await _runServerSync(ServerSyncMode.forceUpload);
    }
  }

  Future<void> _testServerConnection() async {
    final client = ServerSession.instance.client;
    if (client == null) {
      showErrorToast(t.settings.syncServerNotConfigured);
      return;
    }
    setState(() => _serverTesting = true);
    try {
      await client.runServerSync(mode: ServerSyncMode.test);
      if (mounted) showSuccessToast(t.settings.syncTestSuccess);
    } on ServerSyncException catch (e) {
      if (mounted) {
        showErrorToast(
          e.isNotConfigured
              ? t.settings.syncServerNotConfigured
              : '${t.settings.manualSyncFailed}: ${e.message}',
        );
      }
    } catch (e) {
      if (mounted) showErrorToast('${t.settings.manualSyncFailed}: $e');
    } finally {
      if (mounted) setState(() => _serverTesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(globalSettingNotifierProvider);
    final notifier = ref.read(globalSettingNotifierProvider.notifier);
    final configuredSync = isSyncServiceConfigured(state);

    // 完整 C/S 模式：数据只在服务端一份，同步也由服务端执行（浏览器里
    // 客户端侧的 WebDAV / S3 会被 CORS 挡住），因此这里只读状态、触发动作；
    // 开关与凭据仍然写回服务端 `UserSetting`，让服务端排期器立即生效。
    if (AppClientModeStore.isServerMode) {
      return SettingPageShell(
        title: t.settings.sync,
        child: ListView(
          padding: kSettingPagePadding,
          children: [
            settingSectionTitle(
              context,
              t.settings.sync,
              icon: Icons.sync_outlined,
            ),
            _serverSyncCard(),
            settingSectionTitle(
              context,
              t.settings.syncServerSettingsSection,
              icon: Icons.tune_outlined,
            ),
            settingCardGroup([
              _syncServiceType(state, notifier),
              _encryptionKey(state, notifier),
              webdavSync(context, state.syncSetting.syncServiceType),
              if (configuredSync) _autoSync(state, notifier),
              if (configuredSync && state.syncSetting.autoSync)
                _syncInterval(state, notifier),
              if (configuredSync && state.syncSetting.autoSync)
                _syncNotify(state, notifier),
              if (configuredSync) _syncSettings(state, notifier),
              if (configuredSync) _syncPlugins(state, notifier),
            ]),
            const SizedBox(height: 32),
          ],
        ),
      );
    }

    return SettingPageShell(
      title: t.settings.sync,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          settingSectionTitle(
            context,
            t.settings.sync,
            icon: Icons.sync_outlined,
          ),
          settingCardGroup([
            _syncServiceType(state, notifier),
            _encryptionKey(state, notifier),
            webdavSync(context, state.syncSetting.syncServiceType),
            if (configuredSync) _autoSync(state, notifier),
            if (configuredSync && state.syncSetting.autoSync)
              _syncInterval(state, notifier),
            if (configuredSync && state.syncSetting.autoSync)
              _syncNotify(state, notifier),
            if (configuredSync) _syncSettings(state, notifier),
            if (configuredSync) _syncPlugins(state, notifier),
          ]),
          if (configuredSync) ...[
            settingSectionTitle(
              context,
              t.settings.manualSyncSection,
              icon: Icons.cloud_upload_outlined,
            ),
            settingCardGroup([
              _buildManualSyncTile(
                icon: Icons.upload_outlined,
                title: t.settings.uploadToCloud,
                subtitle: t.settings.uploadToCloudSubtitle,
                actionLabel: t.settings.manualUpload,
                busy: _uploading,
                onPressed: _manualUpload,
              ),
              _buildManualSyncTile(
                icon: Icons.download_outlined,
                title: t.settings.downloadFromCloud,
                subtitle: t.settings.downloadFromCloudSubtitle,
                actionLabel: t.settings.manualDownload,
                busy: _downloading,
                onPressed: _manualDownload,
              ),
            ]),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _manualUpload() async {
    final globalSettingStore = GlobalSettingStore.instance;
    setState(() => _uploading = true);
    try {
      try {
        await manualUploadToCloud(
          state: globalSettingStore.state,
          globalSettingStore: globalSettingStore,
          comicFollowNotifier: ref.read(comicFollowNotifierProvider.notifier),
          searchSubscriptionNotifier: ref.read(
            searchSubscriptionNotifierProvider.notifier,
          ),
        );
      } on SyncDecryptionException {
        final confirmed = await _confirmOverwriteCloud();
        if (!mounted || confirmed != true) {
          return;
        }
        await manualUploadToCloud(
          state: globalSettingStore.state,
          globalSettingStore: globalSettingStore,
          comicFollowNotifier: ref.read(comicFollowNotifierProvider.notifier),
          searchSubscriptionNotifier: ref.read(
            searchSubscriptionNotifierProvider.notifier,
          ),
          forceOverwrite: true,
        );
      }
      if (mounted) showSuccessToast(t.settings.manualUploadSuccess);
    } catch (e, s) {
      logger.e('手动上传失败', error: e, stackTrace: s);
      if (mounted) {
        if (e is SyncDecryptionException) {
          showErrorToast(
            t.settings.syncKeyErrorCannotDecrypt,
            title: t.settings.syncKeyErrorTitle,
          );
        } else {
          showErrorToast('${t.settings.manualSyncFailed}: $e');
        }
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<bool?> _confirmOverwriteCloud() {
    return showCalmDialog<bool>(
      context,
      title: t.settings.syncKeyErrorTitle,
      icon: Icons.key_off_outlined,
      tone: CalmTone.warning,
      bodyBuilder: (dialogContext) => Text(
        t.settings.syncKeyOverwriteConfirm,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.bodyCompact,
          color: dialogContext.calm.text2,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.settings.syncKeyContinueUpload,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
  }

  Future<void> _manualDownload() async {
    final globalSettingStore = GlobalSettingStore.instance;
    setState(() => _downloading = true);
    try {
      final appliedComicData = await manualDownloadFromCloud(
        state: globalSettingStore.state,
        globalSettingStore: globalSettingStore,
        comicFollowNotifier: ref.read(comicFollowNotifierProvider.notifier),
        searchSubscriptionNotifier: ref.read(
          searchSubscriptionNotifierProvider.notifier,
        ),
      );
      if (!mounted) return;
      if (appliedComicData) {
        showSuccessToast(t.settings.manualDownloadSuccess);
      } else {
        showInfoToast(t.settings.manualDownloadNoComicData);
      }
    } catch (e, s) {
      logger.e('手动下载失败', error: e, stackTrace: s);
      if (mounted) {
        if (e is SyncDecryptionException) {
          showErrorToast(
            t.settings.syncKeyErrorCannotDecrypt,
            title: t.settings.syncKeyErrorTitle,
          );
        } else {
          showErrorToast('${t.settings.manualSyncFailed}: $e');
        }
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Widget _buildManualSyncTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required bool busy,
    required VoidCallback onPressed,
  }) {
    return CalmListTile(
      leading: settingTileIcon(icon),
      title: title,
      subtitle: subtitle,
      trailing: CalmButton(
        label: actionLabel,
        variant: CalmButtonVariant.tonal,
        size: CalmButtonSize.xs,
        loading: busy,
        onPressed: busy ? null : onPressed,
      ),
    );
  }

  Widget _encryptionKey(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final key = state.syncSetting.encryptionKey;
    return settingActionTile(
      icon: Icons.key_outlined,
      title: t.settings.customEncryptionKey,
      subtitle: key.isEmpty
          ? t.settings.customEncryptionKeyDefault
          : t.settings.customEncryptionKeySet,
      onTap: () => _editEncryptionKey(state.syncSetting, notifier),
    );
  }

  Future<void> _editEncryptionKey(
    SyncSettingState syncSetting,
    GlobalSettingNotifier notifier,
  ) async {
    final controller = TextEditingController(text: syncSetting.encryptionKey);
    final error = ValueNotifier<String?>(null);

    final result = await showCalmDialog<String>(
      context,
      title: t.settings.customEncryptionKey,
      subtitle: t.settings.customEncryptionKeySubtitle,
      icon: Icons.key_outlined,
      bodyBuilder: (dialogContext) => ValueListenableBuilder<String?>(
        valueListenable: error,
        builder: (context, errorText, _) => CalmTextField(
          controller: controller,
          hintText: t.settings.customEncryptionKeyHint,
          prefixIcon: Icons.vpn_key_outlined,
          obscureText: true,
          errorText: errorText,
          onChanged: (_) {
            if (error.value != null) error.value = null;
          },
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () {
            final raw = controller.text;
            // 旧密钥可能不满足新规则；原样不改时直接放行。
            if (raw == syncSetting.encryptionKey) {
              Navigator.of(dialogContext).pop(raw);
              return;
            }
            if (raw.isEmpty) {
              Navigator.of(dialogContext).pop(raw);
              return;
            }
            if (raw.contains(RegExp(r'\s'))) {
              error.value = t.settings.customEncryptionKeyNoSpaces;
              return;
            }
            if (raw.length < _syncKeyMinLength) {
              error.value = t.settings.customEncryptionKeyTooShort(
                min: _syncKeyMinLength,
              );
              return;
            }
            Navigator.of(dialogContext).pop(raw);
          },
        ),
      ],
    );
    controller.dispose();
    error.dispose();

    if (result == null || result == syncSetting.encryptionKey) {
      return;
    }
    notifier.updateSyncSetting(
      (current) => current.copyWith(encryptionKey: result),
    );
    showSuccessToast(t.settings.customEncryptionKeyChanged);
  }

  Widget _syncServiceType(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final syncServiceItems = <SyncServiceType, String>{
      SyncServiceType.none: t.settings.syncServiceNone,
      SyncServiceType.webdav: t.settings.syncServiceWebdav,
      SyncServiceType.s3: t.settings.syncServiceS3,
    };

    return CalmListTile(
      leading: settingTileIcon(Icons.storage_outlined),
      title: t.settings.syncService,
      subtitle: t.settings.syncServiceSubtitle,
      trailing: FluentDropdown<SyncServiceType>(
        value: state.syncSetting.syncServiceType,
        displayValue: syncServiceItems[state.syncSetting.syncServiceType]!,
        items: syncServiceItems,
        onChanged: (SyncServiceType value) {
          if (value == state.syncSetting.syncServiceType) return;
          notifier.updateSyncSetting(
            (current) => current.copyWith(
              syncServiceType: value,
              syncSettings: value == SyncServiceType.none
                  ? false
                  : current.syncSettings,
            ),
          );
        },
      ),
    );
  }

  Widget _autoSync(GlobalSettingState state, GlobalSettingNotifier notifier) {
    return settingSwitchTile(
      icon: Icons.cloud_sync_outlined,
      title: t.settings.autoSync,
      subtitle: t.settings.autoSyncSubtitle,
      value: state.syncSetting.autoSync,
      onChanged: (bool value) {
        notifier.updateSyncSetting(
          (current) => current.copyWith(autoSync: value),
        );
        if (value) {
          eventBus.fire(NoticeSync());
        }
      },
    );
  }

  Widget _syncInterval(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final syncSetting = state.syncSetting;
    return settingActionTile(
      icon: Icons.timer_outlined,
      title: t.settings.syncInterval,
      subtitle: t.settings.syncIntervalSubtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CalmBadge(
            label:
                '${syncSetting.syncInterval} ${syncSetting.syncIntervalUnit.label}',
            tone: CalmBadgeTone.tonal,
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: context.calmMetrics.isMobile ? 20 : 18,
            color: context.calm.text3,
          ),
        ],
      ),
      onTap: () => _editSyncInterval(syncSetting, notifier),
    );
  }

  Future<void> _editSyncInterval(
    SyncSettingState syncSetting,
    GlobalSettingNotifier notifier,
  ) async {
    final controller = TextEditingController(
      text: syncSetting.syncInterval.toString(),
    );
    final error = ValueNotifier<String?>(null);
    var unit = syncSetting.syncIntervalUnit;

    final result = await showCalmDialog<({int value, SyncIntervalUnit unit})>(
      context,
      title: t.settings.syncInterval,
      subtitle: t.settings.syncIntervalSubtitle,
      icon: Icons.timer_outlined,
      bodyBuilder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<String?>(
              valueListenable: error,
              builder: (context, errorText, _) => CalmTextField(
                controller: controller,
                hintText: t.settings.syncIntervalValue,
                prefixIcon: Icons.timer_outlined,
                errorText: errorText,
                keyboardType: TextInputType.number,
                onChanged: (_) {
                  if (error.value != null) error.value = null;
                },
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  t.settings.syncIntervalUnitLabel,
                  style: TextStyle(
                    fontSize: dialogContext.calmMetrics.bodyCompact,
                    color: dialogContext.calm.text2,
                  ),
                ),
                const Spacer(),
                FluentDropdown<SyncIntervalUnit>(
                  value: unit,
                  displayValue: unit.label,
                  items: <SyncIntervalUnit, String>{
                    SyncIntervalUnit.second: t.settings.syncIntervalUnitSecond,
                    SyncIntervalUnit.minute: t.settings.syncIntervalUnitMinute,
                    SyncIntervalUnit.hour: t.settings.syncIntervalUnitHour,
                  },
                  onChanged: (value) {
                    setDialogState(() => unit = value);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () {
            final value = int.tryParse(controller.text.trim());
            if (value == null || value <= 0) {
              error.value = t.settings.syncIntervalInvalid;
              return;
            }
            Navigator.of(dialogContext).pop((value: value, unit: unit));
          },
        ),
      ],
    );
    controller.dispose();
    error.dispose();

    if (result == null) {
      return;
    }
    if (result.value == syncSetting.syncInterval &&
        result.unit == syncSetting.syncIntervalUnit) {
      return;
    }
    notifier.updateSyncSetting(
      (current) => current.copyWith(
        syncInterval: result.value,
        syncIntervalUnit: result.unit,
      ),
    );
    showSuccessToast(t.common.settingSaved);
  }

  Widget _syncNotify(GlobalSettingState state, GlobalSettingNotifier notifier) {
    return settingSwitchTile(
      icon: Icons.notifications_active_outlined,
      title: t.settings.syncNotify,
      subtitle: t.settings.syncNotifySubtitle,
      value: state.syncSetting.syncNotify,
      onChanged: (bool value) {
        notifier.updateSyncSetting(
          (current) => current.copyWith(syncNotify: value),
        );
      },
    );
  }

  Widget _syncSettings(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    return settingSwitchTile(
      icon: Icons.tune_outlined,
      title: t.settings.syncSettings,
      subtitle: t.settings.syncSettingsSubtitle,
      value: state.syncSetting.syncSettings,
      onChanged: (bool value) {
        notifier.updateSyncSetting(
          (current) => current.copyWith(syncSettings: value),
        );
      },
    );
  }

  /// 服务端同步状态卡片 + 动作按钮。
  Widget _serverSyncCard() {
    final status = _serverStatus;
    final error = _serverStatusError;
    final busy = _serverBusy;
    final configured = status?.configured ?? false;
    final running = (status?.running ?? false) || busy;

    final statusLabel = switch (status?.lastStatus) {
      'succeeded' => t.settings.syncServerStatusSucceeded,
      'failed' => t.settings.syncServerStatusFailed,
      'running' => t.settings.syncServerStatusRunning,
      _ => t.settings.syncServerStatusNever,
    };
    final statusTone = switch (status?.lastStatus) {
      'succeeded' => CalmBadgeTone.success,
      'failed' => CalmBadgeTone.danger,
      'running' => CalmBadgeTone.accent,
      _ => CalmBadgeTone.neutral,
    };

    return settingCardGroup([
      CalmListTile(
        leading: settingTileIcon(Icons.cloud_sync_outlined),
        title: t.settings.syncServerCardTitle,
        subtitle: t.settings.syncServerCardSubtitle,
        trailing: CalmBadge(label: statusLabel, tone: statusTone),
      ),
      if (status != null)
        CalmListTile(
          leading: settingTileIcon(Icons.memory_outlined),
          title: t.settings.syncServerDeviceId,
          subtitle: status.deviceId.isEmpty ? '-' : status.deviceId,
          trailing: CalmBadge(
            label: status.service.toUpperCase(),
            tone: CalmBadgeTone.neutral,
          ),
        ),
      if (status != null)
        CalmListTile(
          leading: settingTileIcon(Icons.schedule_outlined),
          title: status.autoSync
              ? t.settings.syncServerAutoSyncOn
              : t.settings.syncServerAutoSyncOff,
          subtitle: status.lastSyncedAtTime == null
              ? t.settings.syncServerStatusNever
              : t.settings.syncServerLastSyncedAt(
                  time: _formatServerTime(status.lastSyncedAtTime!),
                ),
        ),
      if (status?.lastError != null)
        CalmStatusBanner(
          title: t.settings.syncServerLastError(error: status!.lastError!),
          tone: CalmTone.danger,
        ),
      if (error != null) CalmStatusBanner(title: error, tone: CalmTone.warning),
      if (!configured)
        CalmStatusBanner(
          title: t.settings.syncServerNotConfigured,
          tone: CalmTone.warning,
        )
      else if (!(status?.syncSettings ?? false) &&
          !(status?.syncPlugins ?? false))
        CalmStatusBanner(
          title: t.settings.syncServerModeNotice,
          tone: CalmTone.info,
        ),
      if (running) const CalmProgressBar(height: 4),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          CalmButton(
            label: t.settings.syncTestConnection,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.xs,
            loading: _serverTesting,
            onPressed: busy ? null : _testServerConnection,
          ),
          CalmButton(
            label: t.settings.syncNow,
            variant: CalmButtonVariant.primary,
            size: CalmButtonSize.xs,
            loading: _uploading && busy,
            onPressed: busy || !configured
                ? null
                : () => _runServerSync(ServerSyncMode.auto),
          ),
          CalmButton(
            label: t.settings.manualUpload,
            variant: CalmButtonVariant.tonal,
            size: CalmButtonSize.xs,
            onPressed: busy || !configured
                ? null
                : () => _runServerSync(ServerSyncMode.upload),
          ),
          CalmButton(
            label: t.settings.syncForceUpload,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.xs,
            onPressed: busy || !configured ? null : _confirmForceUpload,
          ),
          CalmButton(
            label: t.settings.downloadFromCloud,
            variant: CalmButtonVariant.tonal,
            size: CalmButtonSize.xs,
            loading: _downloading && busy,
            onPressed: busy || !configured
                ? null
                : () => _runServerSync(ServerSyncMode.download),
          ),
          CalmButton(
            label: t.settings.syncServerStatus,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.xs,
            onPressed: busy ? null : _loadServerStatus,
          ),
        ],
      ),
    ]);
  }

  static String _formatServerTime(DateTime time) {
    final local = time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Widget _syncPlugins(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    return settingSwitchTile(
      icon: Icons.extension_outlined,
      title: t.settings.syncPlugins,
      subtitle: t.settings.syncPluginsSubtitle,
      value: state.syncSetting.syncPlugins,
      onChanged: (bool value) {
        notifier.updateSyncSetting(
          (current) => current.copyWith(syncPlugins: value),
        );
      },
    );
  }
}
