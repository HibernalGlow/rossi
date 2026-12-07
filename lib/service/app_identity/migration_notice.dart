import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/app_identity/startup.dart';

/// 首启提示复用现有备份与存储设置页。移动沙盒之间不尝试读写旧应用的私有文件。
class AppIdentityMigrationNotice extends StatefulWidget {
  const AppIdentityMigrationNotice({super.key, required this.child});

  final Widget child;

  @override
  State<AppIdentityMigrationNotice> createState() =>
      _AppIdentityMigrationNoticeState();
}

class _AppIdentityMigrationNoticeState extends State<AppIdentityMigrationNotice>
    with WidgetsBindingObserver {
  int _overlayRetryCount = 0;
  bool _awaitingAndroidPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showNotice());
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
      prepareFreyaRossiStorage(forceRefresh: true);
    }
  }

  Future<void> _showNotice() async {
    final notice = identityMigrationNotice;
    if (!mounted || notice == null) return;
    final dialogContext = navigatorKey.currentState?.overlay?.context;
    if (dialogContext == null) {
      if (_overlayRetryCount < 30) {
        _overlayRetryCount++;
        WidgetsBinding.instance.addPostFrameCallback((_) => _showNotice());
      }
      return;
    }
    identityMigrationNotice = null;

    final status = notice['status'] as String?;
    if (status == 'permission_required') {
      final action = await showDialog<String>(
        context: dialogContext,
        builder: (context) => AlertDialog(
          title: Text(t.appIdentityMigration.freyaPermissionTitle),
          content: Text(
            t.appIdentityMigration.freyaPermissionBody(
              path: (notice['freyaRoot'] as String?) ?? '/storage/emulated/0/.freya',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('later'),
              child: Text(t.common.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('settings'),
              child: Text(t.settings.storage),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop('grant'),
              child: Text(t.settings.freyaGrantPermission),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (action == 'grant') {
        _awaitingAndroidPermission = true;
        await requestAndroidAllFilesAccess();
      } else if (action == 'settings') {
        await appRouter.push(const StorageSettingRoute());
      }
      return;
    }

    if (status == 'divergent_legacy_sources') {
      final candidates = (notice['candidates'] as List?)?.join('\n') ?? '';
      await showDialog<void>(
        context: dialogContext,
        builder: (context) => AlertDialog(
          title: Text(t.appIdentityMigration.freyaDivergentTitle),
          content: Text(
            t.appIdentityMigration.freyaDivergentBody(candidates: candidates),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.common.confirm),
            ),
          ],
        ),
      );
      return;
    }

    final copied = status == 'copied';
    // incompatible：迁移副本是旧版 Breeze 的新结构，打不开，已改名让开。
    // 对用户来说同样是「没能自动搬过来」，走备份导入那条路。
    final failed = status == 'error' || status == 'incompatible';
    final openBackup = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: Text(t.appIdentityMigration.title),
        content: Text(
          copied
              ? t.appIdentityMigration.copied(
                  source: notice['source'] as String,
                )
              : failed
              ? '${t.appIdentityMigration.sandboxImport}\n\n${notice['error']}'
              : (Platform.isAndroid || Platform.isIOS)
              ? t.appIdentityMigration.mobileImport
              : t.appIdentityMigration.sandboxImport,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.common.confirm),
          ),
          if (!copied)
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(t.dataBackup.importData),
            ),
        ],
      ),
    );
    if (mounted && openBackup == true) {
      await appRouter.push(const DataBackupRoute());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
