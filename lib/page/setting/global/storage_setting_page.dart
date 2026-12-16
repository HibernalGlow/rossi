import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/server_storage_section.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

@RoutePage()
class StorageSettingPage extends ConsumerStatefulWidget {
  const StorageSettingPage({super.key});

  @override
  ConsumerState<StorageSettingPage> createState() => _StorageSettingPageState();
}

class _StorageSettingPageState extends ConsumerState<StorageSettingPage> {
  int? _cacheSizeBytes;
  bool _cacheCalculating = false;

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
  }

  Future<void> _loadCacheSize() async {
    if (_cacheCalculating) return;
    // 浏览器没有本地缓存目录，缓存大小固定显示 0。
    if (isWeb) {
      setState(() => _cacheSizeBytes = 0);
      return;
    }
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
            .split(BreezePlatform.pathSeparator)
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

  Widget _customExportPath(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final exportPath = state.customExportPath.trim();
    if (isOhos) return const SizedBox.shrink();
    final m = context.calmMetrics;
    return CalmListTile(
      leading: settingTileIcon(Icons.folder_outlined),
      title: t.settings.customExportPath,
      subtitle: exportPath.isEmpty ? t.settings.notSet : exportPath,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (exportPath.isNotEmpty)
            CalmIconButton(
              icon: Icons.close_rounded,
              size: m.isMobile ? 34 : 26,
              iconSize: m.isMobile ? 18 : 14,
              tooltip: t.common.clear,
              onPressed: () {
                notifier.updateState(
                  (current) => current.copyWith(customExportPath: ''),
                );
                showSuccessToast(t.common.settingSaved);
              },
            ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: m.isMobile ? 20 : 18,
            color: context.calm.text3,
          ),
        ],
      ),
      onTap: () async {
        final selected = await getDirectoryPath();
        if (selected != null && selected.trim().isNotEmpty) {
          notifier.updateState(
            (current) => current.copyWith(customExportPath: selected),
          );
          showSuccessToast(t.common.settingSaved);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(globalSettingNotifierProvider);
    final notifier = ref.read(globalSettingNotifierProvider.notifier);
    final sizeText = _cacheCalculating
        ? t.settings.calculatingCache
        : _formatCacheSize(_cacheSizeBytes);
    // 完整 C/S 模式：数据在 breeze-server，存储页要给出服务端占用与清理入口。
    final serverMode = AppClientModeStore.isServerMode;

    return SettingPageShell(
      title: t.settings.storage,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          settingSectionTitle(
            context,
            t.settings.storage,
            icon: Icons.storage_outlined,
          ),
          settingCardGroup([
            // 浏览器没有本地缓存目录，Web 上不展示本地缓存入口。
            if (!isWeb)
              settingActionTile(
                icon: Icons.cleaning_services_outlined,
                title: t.settings.cache,
                subtitle: sizeText.isEmpty ? t.settings.cache : sizeText,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_cacheCalculating)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: CalmLoading(size: 14),
                      )
                    else if (sizeText.isNotEmpty)
                      CalmBadge(label: sizeText, tone: CalmBadgeTone.neutral),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: context.calmMetrics.isMobile ? 20 : 18,
                      color: context.calm.text3,
                    ),
                  ],
                ),
                onTap: () async {
                  await context.pushRoute(const CacheSettingRoute());
                  if (mounted) await _loadCacheSize();
                },
              ),
            settingCategoryTile(
              icon: Icons.import_export_outlined,
              title: t.settings.dataBackup,
              subtitle: t.settings.dataBackupSubtitle,
              onTap: () => context.pushRoute(const DataBackupRoute()),
            ),
            // 自定义导出目录依赖本地文件系统，Web 上没有意义。
            if (!BreezePlatform.isIOS && !isWeb)
              _customExportPath(state, notifier),
          ]),
          if (serverMode) ...[
            settingSectionTitle(
              context,
              t.settings.serverStorage,
              icon: Icons.dns_outlined,
            ),
            CalmStatusBanner(
              title: t.settings.serverStorageSubtitle,
              tone: CalmTone.info,
            ),
            const SizedBox(height: 12),
            const ServerStorageSection(),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
