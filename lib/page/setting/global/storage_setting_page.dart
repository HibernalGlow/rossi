import 'package:zephyr/page/setting/common/setting_group.dart';

import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/icons/icons.dart';

@RoutePage()
class StorageSettingPage extends StatefulWidget {
  const StorageSettingPage({super.key});

  @override
  State<StorageSettingPage> createState() => _StorageSettingPageState();
}

class _StorageSettingPageState extends State<StorageSettingPage>
    with WidgetsBindingObserver {
  int? _cacheSizeBytes;
  bool _cacheCalculating = false;
  FreyaStorageSnapshot? _freyaSnap;
  bool _freyaBusy = false;
  bool _awaitingAndroidPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _freyaSnap = currentFreyaRossiSnapshot;
    _loadCacheSize();
    _loadFreyaStatus(force: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingAndroidPermission) {
      _awaitingAndroidPermission = false;
      _loadFreyaStatus(force: true);
    }
  }

  Future<void> _loadFreyaStatus({required bool force}) async {
    if (_freyaBusy) return;
    if (!force && _freyaSnap != null) return;
    setState(() => _freyaBusy = true);
    try {
      final snap = await prepareFreyaRossiStorage(forceRefresh: force);
      if (!mounted) return;
      setState(() {
        _freyaSnap = snap ?? currentFreyaRossiSnapshot;
        _freyaBusy = false;
      });
      if (force && snap?.status == 'migrated') {
        showSuccessToast(t.settings.freyaMigratedRestartHint);
      } else if (force && snap?.isPermissionRequired == true) {
        showSuccessToast(t.settings.freyaStillNeedsPermission);
      } else if (force && snap?.isActive == true) {
        showSuccessToast(t.settings.freyaUpToDate);
      }
    } catch (e, st) {
      logger.e('Freya status check failed', error: e, stackTrace: st);
      if (mounted) setState(() => _freyaBusy = false);
    }
  }

  Future<void> _loadCacheSize() async {
    if (_cacheCalculating) return;
    setState(() => _cacheCalculating = true);

    try {
      final cachePath = await getCachePath();
      final directory = Directory(cachePath);
      if (!await directory.exists()) {
        if (!mounted) return;
        setState(() {
          _cacheSizeBytes = 0;
          _cacheCalculating = false;
        });
        return;
      }

      int totalSize = 0;
      final entities = directory.listSync(recursive: true);
      for (final entity in entities) {
        final isSentry = entity.path
            .split(Platform.pathSeparator)
            .contains('sentry');
        if (entity is File && !isSentry) {
          try {
            totalSize += await entity.length();
          } on FileSystemException {
            continue;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _cacheSizeBytes = totalSize;
        _cacheCalculating = false;
      });
    } catch (e, st) {
      logger.e(e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _cacheSizeBytes = null;
        _cacheCalculating = false;
      });
    }
  }

  String _formatCacheSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes == 0) return '0 B';

    const gb = 1 << 30;
    const mb = 1 << 20;
    const kb = 1 << 10;

    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(2)} GB';
    } else if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(1)} MB';
    } else if (bytes >= kb) {
      return '${(bytes / kb).toStringAsFixed(1)} KB';
    } else {
      return '$bytes B';
    }
  }

  Widget _freyaSection() {
    final snap = _freyaSnap;
    final String statusText;
    if (snap == null) {
      statusText = t.settings.freyaStatusPrivate;
    } else if (snap.status == 'migrated') {
      statusText = t.settings.freyaStatusMigrated;
    } else if (snap.isActive) {
      statusText = t.settings.freyaStatusActive;
    } else if (snap.isPermissionRequired) {
      statusText = t.settings.freyaStatusPermissionRequired;
    } else if (snap.isDivergent) {
      statusText = t.settings.freyaStatusDivergent;
    } else {
      statusText = t.settings.freyaStatusPrivate;
    }

    final displayPath =
        snap?.projectRoot ??
        snap?.freyaRoot ??
        freyaHostRoot(Platform.operatingSystem, Platform.environment) ??
        t.settings.notSet;

    final versionsText = t.settings.freyaVersions(
      layout: snap?.dataLayoutVersion ?? 1,
      data: snap?.dataVersion ?? 2,
      schema: snap?.schemaVersion ?? 5,
    );

    return SettingSectionCard(
      children: [
        ListTile(
          leading: const GlyphIcon(AppGlyphs.folder),
          title: Text(t.settings.freyaSection),
          subtitle: Text(statusText),
        ),
        ListTile(
          leading: const GlyphIcon(AppGlyphs.folderCopy),
          title: Text(t.settings.freyaPathLabel),
          subtitle: Text(
            displayPath,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const GlyphIcon(AppGlyphs.copy, size: 18),
          onTap: () {
            Clipboard.setData(ClipboardData(text: displayPath));
            showSuccessToast(t.common.copy);
          },
        ),
        ListTile(
          leading: const GlyphIcon(AppGlyphs.info),
          title: Text(versionsText),
          subtitle: snap?.migratedFrom != null
              ? Text(
                  t.settings.freyaMigratedFrom(source: snap!.migratedFrom!),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (Platform.isAndroid)
                  CalmButton(
                    label: t.settings.freyaGrantPermission,
                    variant: snap?.isActive == true
                        ? CalmButtonVariant.tonal
                        : CalmButtonVariant.primary,
                    onPressed: _freyaBusy
                        ? null
                        : () async {
                            _awaitingAndroidPermission = true;
                            await requestAndroidAllFilesAccess();
                          },
                  ),
                CalmButton(
                  label: t.settings.freyaDetectAndMigrate,
                  variant: CalmButtonVariant.tonal,
                  onPressed: _freyaBusy
                      ? null
                      : () => _loadFreyaStatus(force: true),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _customExportPath(GlobalSettingState state, GlobalSettingCubit cubit) {
    final exportPath = state.customExportPath.trim();
    return ListTile(
      leading: const GlyphIcon(AppGlyphs.folder),
      title: Text(t.settings.customExportPath),
      subtitle: Text(
        exportPath.isEmpty ? t.settings.notSet : exportPath,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (exportPath.isNotEmpty)
            IconButton(
              icon: const GlyphIcon(AppGlyphs.close, size: 20),
              tooltip: t.common.clear,
              onPressed: () {
                cubit.updateState(
                  (current) => current.copyWith(customExportPath: ''),
                );
                showSuccessToast(t.common.settingSaved);
              },
            ),
          const GlyphIcon(AppGlyphs.chevronForward),
        ],
      ),
      onTap: () async {
        final selected = await getDirectoryPath();
        if (selected != null && selected.trim().isNotEmpty) {
          cubit.updateState(
            (current) => current.copyWith(customExportPath: selected),
          );
          showSuccessToast(t.common.settingSaved);
        }
      },
    );
  }

  Widget _exportIncludeCover(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    return SettingGroup.switchTile(
      leading: const GlyphIcon(AppGlyphs.photos),
      title: Text(t.settings.exportIncludeCover),
      subtitle: Text(t.settings.exportIncludeCoverSubtitle),
      value: state.exportIncludeCover,
      onChanged: (bool value) {
        cubit.updateState(
          (current) => current.copyWith(exportIncludeCover: value),
        );
        showSuccessToast(t.common.settingSaved);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<GlobalSettingCubit>();
    final state = cubit.state;
    final sizeText = _cacheCalculating
        ? t.settings.calculatingCache
        : _formatCacheSize(_cacheSizeBytes);

    return SettingPageShell(
      title: t.settings.storage,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          SettingSectionCard(
            children: [
              ListTile(
                leading: const GlyphIcon(AppGlyphs.broom),
                title: Text(t.settings.cache),
                subtitle: Text(sizeText.isEmpty ? t.settings.cache : sizeText),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () async {
                  await context.pushRoute(const CacheSettingRoute());
                  if (mounted) await _loadCacheSize();
                },
              ),
              ListTile(
                leading: const GlyphIcon(AppGlyphs.arrowUp),
                title: Text(t.settings.dataBackup),
                subtitle: Text(t.settings.dataBackupSubtitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () => context.pushRoute(const DataBackupRoute()),
              ),
              if (!Platform.isIOS) _customExportPath(state, cubit),
              // 不跟着上一条一起被 iOS 挡掉：iOS 导出的就是 zip，这一样照样生效。
              _exportIncludeCover(state, cubit),
            ],
          ),
          const SizedBox(height: 16),
          _freyaSection(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
