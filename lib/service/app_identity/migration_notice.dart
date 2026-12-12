import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireDialogShell;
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
  OverlayEntry? _entry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showNotice());
  }

  @override
  void dispose() {
    _entry?.remove();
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

  /// 直接把对话框作为 OverlayEntry 插到 Navigator 根 Overlay 的最上层。
  ///
  /// 用 `showDialog` 时弹窗会被启动流程里后插入的全屏浮层（启动页、引导层、
  /// toast/memory overlay 等）盖在下面，表现为「弹窗闪一下就没了」。这里绕开
  /// Navigator 的 dialog route，插到 stack 末尾 (= 最高 z 序)，且插入后不再有
  /// 其它 entry 抢到它上面。
  Future<T?> _showTopDialog<T>({
    required Widget Function(void Function(T?) close) build,
  }) async {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) {
      if (_overlayRetryCount < 30) {
        _overlayRetryCount++;
        WidgetsBinding.instance.addPostFrameCallback((_) => _showNotice());
      }
      return null;
    }
    _entry?.remove();
    final completer = Completer<T?>();
    late final OverlayEntry entry;
    void close(T? value) {
      if (entry.mounted) entry.remove();
      if (identical(_entry, entry)) _entry = null;
      if (!completer.isCompleted) completer.complete(value);
    }

    entry = OverlayEntry(
      builder: (_) => Material(
        color: const Color(0x80000000),
        child: Center(child: build(close)),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    return completer.future;
  }

  Future<void> _showNotice() async {
    var notice = identityMigrationNotice;
    // 启动期的快照可能早于平台通道就绪而被丢弃；UI 首帧后再核对一次，
    // 保证 Android 未授予「所有文件访问权限」时一定能看到引导。
    if (notice == null && (Platform.isAndroid || Platform.isIOS)) {
      final snap = await prepareFreyaRossiStorage(forceRefresh: true);
      if (!mounted) return;
      if (snap != null &&
          snap.needsUserAction &&
          (snap.isPermissionRequired || snap.isDivergent)) {
        notice = <String, dynamic>{
          'status': snap.status,
          if (snap.freyaRoot != null) 'freyaRoot': snap.freyaRoot,
          if (snap.message != null) 'message': snap.message,
          if (snap.legacyCandidates.isNotEmpty)
            'candidates': snap.legacyCandidates,
        };
      }
    }
    if (!mounted || notice == null) return;
    identityMigrationNotice = null;

    final activeNotice = notice;
    final status = activeNotice['status'] as String?;
    if (status == 'permission_required') {
      final action = await _showTopDialog<String>(
        build: (close) => VenireDialogShell(
          title: t.appIdentityMigration.freyaPermissionTitle,
          icon: Icons.folder_open_rounded,
          actions: [
            TextButton(
              onPressed: () => close('later'),
              child: Text(t.common.cancel),
            ),
            TextButton(
              onPressed: () => close('settings'),
              child: Text(t.settings.storage),
            ),
            FilledButton(
              onPressed: () => close('grant'),
              child: Text(t.settings.freyaGrantPermission),
            ),
          ],
          child: Text(
            t.appIdentityMigration.freyaPermissionBody(
              path:
                  (activeNotice['freyaRoot'] as String?) ??
                  '/storage/emulated/0/.freya',
            ),
          ),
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
      final candidates = (activeNotice['candidates'] as List?)?.join('\n') ?? '';
      await _showTopDialog<void>(
        build: (close) => VenireDialogShell(
          title: t.appIdentityMigration.freyaDivergentTitle,
          icon: Icons.warning_amber_rounded,
          actions: [
            FilledButton(
              onPressed: () => close(null),
              child: Text(t.common.confirm),
            ),
          ],
          child: Text(
            t.appIdentityMigration.freyaDivergentBody(candidates: candidates),
          ),
        ),
      );
      return;
    }

    final copied = status == 'copied';
    // incompatible：迁移副本是旧版 Breeze 的新结构，打不开，已改名让开。
    // 对用户来说同样是「没能自动搬过来」，走备份导入那条路。
    final failed = status == 'error' || status == 'incompatible';
    final openBackup = await _showTopDialog<bool>(
      build: (close) => VenireDialogShell(
        title: t.appIdentityMigration.title,
        icon: Icons.drive_file_move_rounded,
        actions: [
          TextButton(
            onPressed: () => close(false),
            child: Text(t.common.confirm),
          ),
          if (!copied)
            FilledButton(
              onPressed: () => close(true),
              child: Text(t.dataBackup.importData),
            ),
        ],
        child: Text(
          copied
              ? t.appIdentityMigration.copied(
                  source: activeNotice['source'] as String,
                )
              : failed
              ? '${t.appIdentityMigration.sandboxImport}\n\n${activeNotice['error']}'
              : (Platform.isAndroid || Platform.isIOS)
              ? t.appIdentityMigration.mobileImport
              : t.appIdentityMigration.sandboxImport,
        ),
      ),
    );
    if (mounted && openBackup == true) {
      await appRouter.push(const DataBackupRoute());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
