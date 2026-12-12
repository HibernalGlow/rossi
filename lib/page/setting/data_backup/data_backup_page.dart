import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';

import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/service/update/check_update.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/system/permission.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:zephyr/page/setting/data_backup/method.dart';
import 'package:zephyr/icons/icons.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3ELoadingIndicator;

@RoutePage()
class DataBackupPage extends StatefulWidget {
  const DataBackupPage({super.key});

  @override
  State<DataBackupPage> createState() => _DataBackupPageState();
}

class _DataBackupPageState extends State<DataBackupPage> {
  @override
  Widget build(BuildContext context) => SettingPageShell(
    title: t.dataBackup.title,
    description: t.settings.dataBackupSubtitle,
    child: ListView(
      padding: kSettingPagePadding,
      children: const [DataBackupControls(), SizedBox(height: 32)],
    ),
  );
}

/// 存储页与同步页共用本地备份操作，不依赖云同步服务或开关。
class DataBackupControls extends StatefulWidget {
  const DataBackupControls({super.key});

  @override
  State<DataBackupControls> createState() => _DataBackupControlsState();
}

class _DataBackupControlsState extends State<DataBackupControls> {
  bool _includeDownloads = true;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingSectionCard(
          title: t.dataBackup.exportSection,
          icon: AppGlyphs.arrowUp,
          children: [
            SettingGroup.switchTile(
              leading: const GlyphIcon(AppGlyphs.folder),
              title: Text(t.dataBackup.includeDownloads),
              subtitle: Text(t.dataBackup.includeDownloadsSubtitle),
              value: _includeDownloads,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _includeDownloads = value),
            ),
            ListTile(
              leading: const GlyphIcon(AppGlyphs.archive),
              title: Text(t.dataBackup.exportData),
              subtitle: Text(t.dataBackup.exportDataSubtitle),
              trailing: const GlyphIcon(AppGlyphs.chevronForward),
              onTap: _busy ? null : _exportData,
            ),
          ],
        ),
        SettingSectionCard(
          title: t.dataBackup.importSection,
          icon: AppGlyphs.download,
          children: [
            ListTile(
              leading: const GlyphIcon(AppGlyphs.archive),
              title: Text(t.dataBackup.importData),
              subtitle: Text(t.dataBackup.importDataSubtitle),
              trailing: const GlyphIcon(AppGlyphs.chevronForward),
              onTap: _busy ? null : _importData,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _exportData() async {
    // Android 写入用户自选目录需要「所有文件访问」权限，否则会 Permission denied
    final granted = await requestExportPermission();
    if (!granted) {
      showErrorToast(t.comicInfo.exportPermissionDenied);
      return;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = '$appDisplayName-export-$timestamp.zip';
    late final String zipPath;

    // iOS / OHOS 没有可写的目录路径：先写缓存，再走系统分享/另存为。
    if (Platform.isIOS || isOhos) {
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
      } else if (Platform.isIOS) {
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
      config = await readBackupConfig(filePath, skipCopy: Platform.isAndroid);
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

  void _setBusy(bool value) {
    if (mounted) setState(() => _busy = value);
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
    if (Platform.isAndroid) {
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

  void _showLoadingDialog(String message) {
    showPopupPanel<void>(
      context: context,
      // 原 showDialog 的 barrierDismissible: false 新入口没有，已删除；
      // 新弹层遮罩恒可点关，这个加载层从此也能点外面关掉。
      builder: (context) => PopScope(
        canPop: false,
        child: PopupPanel(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: M3ELoadingIndicator(size: 20),
              ),
              const SizedBox(width: 20),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showResultDialog(String title, String message) async {
    if (!mounted) return;
    await showPopupPanel<void>(
      context: context,
      builder: (context) => PopupPanel(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.common.ok),
          ),
        ],
      ),
    );
  }

  Future<bool> _showImportConfirmDialog({
    required String exportedVersion,
    required String currentVersion,
    required bool includeDownloads,
  }) async {
    if (!mounted) return false;
    final versionMismatch = exportedVersion != currentVersion;

    final result = await showPopupPanel<bool>(
      context: context,
      builder: (context) => PopupPanel(
        title: Text(t.dataBackup.importTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.dataBackup.importConfirm),
              if (includeDownloads) ...[
                const SizedBox(height: 12),
                Text(t.dataBackup.includesDownloadsWarning),
              ],
              if (versionMismatch) ...[
                const SizedBox(height: 12),
                Text(
                  t.dataBackup.versionMismatch,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(t.dataBackup.exportedVersion(version: exportedVersion)),
                Text(t.dataBackup.currentVersion(version: currentVersion)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.common.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.dataBackup.kContinue),
          ),
        ],
      ),
    );

    return result == true;
  }

  Future<void> _showRestartDialog() async {
    if (!mounted) return;
    await showPopupPanel<void>(
      context: context,
      builder: (context) => PopupPanel(
        title: Text(t.dataBackup.importSuccess),
        content: Text(t.dataBackup.restartPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.common.ok),
          ),
        ],
      ),
    );
  }
}
