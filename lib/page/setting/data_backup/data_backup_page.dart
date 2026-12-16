import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/service/update/check_update.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/system/permission.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:zephyr/page/setting/data_backup/method.dart';
import 'package:zephyr/page/setting/data_backup/server_backup.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

@RoutePage()
class DataBackupPage extends ConsumerStatefulWidget {
  const DataBackupPage({super.key});

  @override
  ConsumerState<DataBackupPage> createState() => _DataBackupPageState();
}

class _DataBackupPageState extends ConsumerState<DataBackupPage> {
  bool _includeDownloads = true;
  bool _busy = false;

  /// 完整 C/S 模式下整库备份由服务端导出 / 导入 JSON；本地模式仍是 zip。
  bool get _serverMode => AppClientModeStore.isServerMode;

  @override
  Widget build(BuildContext context) {
    return SettingPageShell(
      title: t.dataBackup.title,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          settingSectionTitle(
            context,
            t.dataBackup.exportSection,
            icon: Icons.file_upload_outlined,
          ),
          settingCardGroup([
            settingSwitchTile(
              icon: Icons.folder_outlined,
              title: t.dataBackup.includeDownloads,
              subtitle: t.dataBackup.includeDownloadsSubtitle,
              value: _includeDownloads,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _includeDownloads = value),
            ),
            settingActionTile(
              icon: Icons.archive_outlined,
              title: t.dataBackup.exportData,
              subtitle: _serverMode
                  ? t.dataBackup.serverExportHint
                  : t.dataBackup.exportDataSubtitle,
              onTap: _busy ? null : _exportData,
            ),
          ]),
          settingSectionTitle(
            context,
            t.dataBackup.importSection,
            icon: Icons.file_download_outlined,
          ),
          settingCardGroup([
            settingActionTile(
              icon: Icons.unarchive_outlined,
              title: t.dataBackup.importData,
              subtitle: _serverMode
                  ? t.dataBackup.serverImportHint
                  : t.dataBackup.importDataSubtitle,
              onTap: _busy ? null : _importData,
            ),
          ]),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _exportData() async {
    // 完整 C/S 模式：整库备份由服务端导出，客户端只负责落盘 / 浏览器下载。
    if (_serverMode) {
      await _exportServerData();
      return;
    }
    // 浏览器不能写用户目录或缓存目录：导出经由 breeze-server 的流式下载完成。
    if (isWeb) {
      showErrorToast(t.web.localFileUnsupported);
      return;
    }
    // Android 写入用户自选目录需要「所有文件访问」权限，否则会 Permission denied
    final granted = await requestExportPermission();
    if (!granted) {
      showErrorToast(t.comicInfo.exportPermissionDenied);
      return;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'Breeze-export-$timestamp.zip';
    late final String zipPath;

    // iOS / OHOS 没有可写的目录路径：先写缓存，再走系统分享/另存为。
    if (BreezePlatform.isIOS || isOhos) {
      final cachePath = await getCachePath();
      zipPath = p.join(cachePath, fileName);
    } else {
      String? selectedDir;
      try {
        selectedDir = await getDirectoryPath();
      } catch (e, s) {
        logger.e('选择导出目录失败', error: e, stackTrace: s);
        showErrorToast('${t.dataBackup.selectExportDirFailed}：$e');
        return;
      }

      if (selectedDir == null || selectedDir.trim().isEmpty) return;
      zipPath = p.join(selectedDir, fileName);
    }

    if (!mounted) return;
    _setBusy(true);
    _showLoadingDialog(t.dataBackup.exporting);

    try {
      await exportBreezeBackup(
        zipPath: zipPath,
        includeDownloads: _includeDownloads,
      );
      if (!mounted) return;
      Navigator.of(context).pop();

      if (isOhos) {
        final saved = await saveOhosFileToPicker(
          zipPath,
          suggestedName: fileName,
        );
        if (saved) {
          showSuccessToast(t.dataBackup.exportSuccess);
          try {
            await File(zipPath).delete();
          } catch (_) {}
        }
      } else if (BreezePlatform.isIOS) {
        // 先提示再弹系统分享面板，避免对话框盖住分享 UI
        showSuccessToast(t.dataBackup.exportShareHint);
        await openFileWithSystem(zipPath);
      } else {
        await _showResultDialog(
          t.dataBackup.exportSuccess,
          t.dataBackup.savedTo(path: zipPath),
        );
      }
    } catch (e, s) {
      if (mounted) Navigator.of(context).pop();
      logger.e('导出数据失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.exportFailed}：$e');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _importData() async {
    // 完整 C/S 模式：备份上传到服务端，由服务端在事务里清库 + 恢复。
    if (_serverMode) {
      await _importServerData();
      return;
    }
    if (!mounted) return;
    _setBusy(true);
    _showLoadingDialog(t.dataBackup.processingBackup);

    final String? filePath;
    try {
      filePath = await _pickImportZipPath();
    } catch (e, s) {
      if (mounted) Navigator.of(context).pop();
      logger.e('选择备份文件失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.selectBackupFailed}：$e');
      _setBusy(false);
      return;
    }

    if (filePath == null) {
      if (mounted) Navigator.of(context).pop();
      _setBusy(false);
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    _showLoadingDialog(t.dataBackup.readingBackup);

    late final BackupConfig config;
    try {
      config = await readBackupConfig(
        filePath,
        skipCopy: BreezePlatform.isAndroid,
      );
    } catch (e, s) {
      if (mounted) Navigator.of(context).pop();
      logger.e('读取备份失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.readBackupFailed}：$e');
      _setBusy(false);
      return;
    }

    if (!mounted) {
      _cleanupImportCache(config);
      _setBusy(false);
      return;
    }
    Navigator.of(context).pop();

    final currentVersion = await getAppVersion();
    final confirmed = await _showImportConfirmDialog(
      exportedVersion: config.version,
      currentVersion: currentVersion,
      includeDownloads: config.includeDownloads,
    );

    if (!confirmed) {
      _cleanupImportCache(config);
      _setBusy(false);
      return;
    }

    if (!mounted) {
      _cleanupImportCache(config);
      _setBusy(false);
      return;
    }
    _showLoadingDialog(t.dataBackup.importing);

    try {
      await applyBreezeBackupImport(config);
      if (!mounted) return;
      Navigator.of(context).pop();
      await _showRestartDialog();
    } catch (e, s) {
      if (mounted) Navigator.of(context).pop();
      logger.e('导入数据失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.importFailed}：$e');
    } finally {
      _setBusy(false);
    }
  }

  // ---------------- 完整 C/S 模式：服务端整库备份 ----------------

  /// `GET /api/v1/backup/export`：服务端导出整库 JSON，客户端负责落地。
  Future<void> _exportServerData() async {
    final client = ServerSession.instance.client;
    if (client == null) {
      showErrorToast(t.settings.syncServerNotConfigured);
      return;
    }
    _setBusy(true);
    _showLoadingDialog(t.dataBackup.exporting);
    // 加载弹窗弹出后只允许关一次：后续步骤失败时不能再 pop 到页面路由。
    var loadingOpen = true;
    try {
      final file = await client.exportServerBackupBytes(
        includeDownloads: _includeDownloads,
      );
      if (mounted) {
        Navigator.of(context).pop();
        loadingOpen = false;
      }
      if (file.isEmpty) {
        showErrorToast(t.dataBackup.exportFailed);
        return;
      }
      final fileName = serverBackupFileName(
        file.fileName,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      );
      final result = await ServerBackupFiles.instance.saveExport(
        file.bytes,
        fileName,
      );
      if (!mounted) return;
      switch (result.status) {
        case ServerBackupExportStatus.cancelled:
          // 浏览器里没有「用户取消」：返回 false 说明下载没能启动。
          if (isWeb) showErrorToast(t.dataBackup.webDownloadFailed);
          return;
        case ServerBackupExportStatus.browserDownload:
          showSuccessToast(t.dataBackup.webDownloadStarted);
        case ServerBackupExportStatus.saved:
          await _showResultDialog(
            t.dataBackup.exportSuccess,
            t.dataBackup.savedTo(path: result.path ?? ''),
          );
      }
    } catch (e, s) {
      if (mounted && loadingOpen) Navigator.of(context).pop();
      logger.e('导出服务端备份失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.exportFailed}：$e');
    } finally {
      _setBusy(false);
    }
  }

  /// `POST /api/v1/backup/import`：把选中的 JSON 交给服务端恢复。
  Future<void> _importServerData() async {
    final client = ServerSession.instance.client;
    if (client == null) {
      showErrorToast(t.settings.syncServerNotConfigured);
      return;
    }
    _setBusy(true);

    final PickedServerBackup? picked;
    try {
      picked = await ServerBackupFiles.instance.pickBackup();
    } catch (e, s) {
      logger.e('选择服务端备份文件失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.selectBackupFailed}：$e');
      _setBusy(false);
      return;
    }
    if (picked == null || !mounted) {
      _setBusy(false);
      return;
    }

    final confirmed = await _showServerImportConfirmDialog(
      fileName: picked.fileName,
    );
    if (!confirmed || !mounted) {
      _setBusy(false);
      return;
    }

    _showLoadingDialog(t.dataBackup.importing);
    var loadingOpen = true;
    try {
      await client.importServerBackupBytes(
        picked.bytes,
        restoreDownloads: _includeDownloads,
      );
      // 服务端已换库：重新拉一次客户端缓存，避免页面还显示旧数据。
      await _refreshAfterServerRestore();
      if (!mounted) return;
      Navigator.of(context).pop();
      loadingOpen = false;
      await _showResultDialog(
        t.dataBackup.importSuccess,
        t.dataBackup.serverImportSuccess,
      );
    } catch (e, s) {
      if (mounted && loadingOpen) Navigator.of(context).pop();
      logger.e('导入服务端备份失败', error: e, stackTrace: s);
      showErrorToast('${t.dataBackup.importFailed}：$e');
    } finally {
      _setBusy(false);
    }
  }

  /// 恢复成功后刷新追更 / 插件 / 全局设置。
  Future<void> _refreshAfterServerRestore() async {
    if (!mounted) return;
    final globalSettingNotifier = ref.read(
      globalSettingNotifierProvider.notifier,
    );
    final comicFollowNotifier = ref.read(comicFollowNotifierProvider.notifier);
    final searchSubscriptionNotifier = ref.read(
      searchSubscriptionNotifierProvider.notifier,
    );
    final pluginRegistryNotifier = ref.read(pluginRegistryProvider.notifier);
    try {
      await globalSettingNotifier.initBox();
    } catch (e, s) {
      logger.w('恢复后刷新全局设置失败', error: e, stackTrace: s);
    }
    try {
      await comicFollowNotifier.loadFromDatabase();
    } catch (e, s) {
      logger.w('恢复后刷新追更列表失败', error: e, stackTrace: s);
    }
    try {
      await searchSubscriptionNotifier.loadFromDatabase();
    } catch (e, s) {
      logger.w('恢复后刷新搜索订阅列表失败', error: e, stackTrace: s);
    }
    try {
      await pluginRegistryNotifier.refresh();
    } catch (e, s) {
      logger.w('恢复后刷新插件注册表失败', error: e, stackTrace: s);
    }
  }

  /// C/S 模式导入确认：只提示「会覆盖服务端数据」，没有本地版本比对。
  Future<bool> _showServerImportConfirmDialog({
    required String fileName,
  }) async {
    if (!mounted) return false;
    final result = await showCalmDialog<bool>(
      context,
      title: t.dataBackup.importTitle,
      icon: Icons.unarchive_outlined,
      tone: CalmTone.warning,
      bodyBuilder: (dialogContext) {
        final c = dialogContext.calm;
        final m = dialogContext.calmMetrics;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.dataBackup.serverImportConfirm,
              style: TextStyle(
                fontSize: m.bodyCompact,
                color: c.text2,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    fileName,
                    style: TextStyle(fontSize: m.label, color: c.text2),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                CalmBadge(label: 'JSON', tone: CalmBadgeTone.neutral),
              ],
            ),
            if (_includeDownloads) ...[
              const SizedBox(height: 12),
              CalmStatusBanner(
                title: t.dataBackup.includesDownloadsWarning,
                tone: CalmTone.warning,
              ),
            ],
          ],
        );
      },
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.dataBackup.kContinue,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    return result == true;
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => _busy = value);
  }

  /// 不可中断的加载弹窗：`barrierDismissible: false` + `preventPop: true`，
  /// 避免用户返回键关掉弹窗后，调用处的 Navigator.pop() 误关真正的页面路由。
  void _showLoadingDialog(String message) {
    showCalmDialog<void>(
      context,
      title: message,
      icon: Icons.hourglass_top_rounded,
      barrierDismissible: false,
      preventPop: true,
      bodyBuilder: (dialogContext) => const CalmProgressBar(height: 5),
    );
  }

  Future<void> _showResultDialog(String title, String message) async {
    if (!mounted) return;
    await showCalmDialog<void>(
      context,
      title: title,
      icon: Icons.task_alt_rounded,
      tone: CalmTone.success,
      bodyBuilder: (dialogContext) => Text(
        message,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.bodyCompact,
          color: dialogContext.calm.text2,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    );
  }

  /// 选择要导入的 zip 备份文件。
  ///
  /// Android 上使用原生 MethodChannel 选择器，把文件直接拷贝到应用缓存，
  /// 绕过 [file_selector] 选择大文件时把整个文件读入内存导致的 OOM；
  /// 其他平台继续使用 [file_selector]。
  Future<String?> _pickImportZipPath() async {
    if (isOhos) {
      logger.i('OHOS 平台，使用系统文件选择器');
      return pickOhosFile(suffixes: const ['zip']);
    }
    if (BreezePlatform.isAndroid) {
      logger.i('Android 平台，使用原生选择器');
      return pickBackupZipAndroid();
    }

    logger.i('非 Android 平台，使用 file_selector');
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'zip',
          extensions: ['zip'],
          uniformTypeIdentifiers: ['public.zip-archive'],
        ),
      ],
    );
    return file?.path;
  }

  void _cleanupImportCache(BackupConfig config) {
    try {
      Directory(config.cacheDir).deleteSync(recursive: true);
    } catch (_) {}
  }

  Future<bool> _showImportConfirmDialog({
    required String exportedVersion,
    required String currentVersion,
    required bool includeDownloads,
  }) async {
    if (!mounted) return false;
    final versionMismatch = exportedVersion != currentVersion;

    final result = await showCalmDialog<bool>(
      context,
      title: t.dataBackup.importTitle,
      icon: Icons.unarchive_outlined,
      tone: versionMismatch ? CalmTone.warning : CalmTone.info,
      bodyBuilder: (dialogContext) {
        final c = dialogContext.calm;
        final m = dialogContext.calmMetrics;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.dataBackup.importConfirm,
              style: TextStyle(
                fontSize: m.bodyCompact,
                color: c.text2,
                height: 1.5,
              ),
            ),
            if (includeDownloads) ...[
              const SizedBox(height: 12),
              CalmStatusBanner(
                title: t.dataBackup.includesDownloadsWarning,
                tone: CalmTone.warning,
              ),
            ],
            if (versionMismatch) ...[
              const SizedBox(height: 12),
              CalmStatusBanner(
                title: t.dataBackup.versionMismatch,
                tone: CalmTone.danger,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.dataBackup.exportedVersion(version: exportedVersion),
                      style: TextStyle(fontSize: m.label, color: c.text2),
                    ),
                  ),
                  CalmBadge(
                    label: exportedVersion,
                    tone: CalmBadgeTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.dataBackup.currentVersion(version: currentVersion),
                      style: TextStyle(fontSize: m.label, color: c.text2),
                    ),
                  ),
                  CalmBadge(label: currentVersion, tone: CalmBadgeTone.accent),
                ],
              ),
            ],
          ],
        );
      },
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.dataBackup.kContinue,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );

    return result == true;
  }

  Future<void> _showRestartDialog() async {
    if (!mounted) return;
    await showCalmDialog<void>(
      context,
      title: t.dataBackup.importSuccess,
      icon: Icons.restart_alt_rounded,
      tone: CalmTone.success,
      bodyBuilder: (dialogContext) => Text(
        t.dataBackup.restartPrompt,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.bodyCompact,
          color: dialogContext.calm.text2,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    );
  }
}
