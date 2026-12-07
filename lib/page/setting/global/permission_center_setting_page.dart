import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/widgets/toast.dart';

typedef PermissionStatusLoader = Future<Map<String, dynamic>?> Function();
typedef PermissionRequester = Future<bool> Function(String permission);

/// 权限中心：展示应用核心系统权限的实时状态，支持随时主动重新申请或直达系统设置页
/// （解决覆盖安装、升级或曾拒绝授权导致首启弹窗被跳过后无法再次授权的问题）。
class PermissionCenterSettingPage extends StatefulWidget {
  const PermissionCenterSettingPage({
    super.key,
    this.isAndroidOverride,
    this.statusLoader,
    this.permissionRequester,
  });

  final bool? isAndroidOverride;
  final PermissionStatusLoader? statusLoader;
  final PermissionRequester? permissionRequester;

  @override
  State<PermissionCenterSettingPage> createState() =>
      _PermissionCenterSettingPageState();
}

class _PermissionCenterSettingPageState
    extends State<PermissionCenterSettingPage>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _status;
  bool _loading = true;
  bool _awaitingReturn = false;
  String? _lastRequestedKey;

  bool get _isAndroid => widget.isAndroidOverride ?? Platform.isAndroid;

  bool _isEnglish(BuildContext context) =>
      Localizations.localeOf(context).languageCode.toLowerCase() == 'en';

  String _tr(BuildContext context, String zh, String en) =>
      _isEnglish(context) ? en : zh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus(syncFreya: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingReturn) {
      _awaitingReturn = false;
      _refreshStatus(syncFreya: true);
    }
  }

  Future<Map<String, dynamic>?> _fetchStatus() async {
    if (widget.statusLoader != null) {
      return widget.statusLoader!();
    }
    if (!_isAndroid) {
      return <String, dynamic>{
        'platform': Platform.operatingSystem,
        'freyaRoot': freyaHostRoot(
          Platform.operatingSystem,
          Platform.environment,
        ),
        'allFilesAccess': true,
        'notifications': true,
        'storage': true,
        'installPackages': true,
        'batteryOptimization': true,
      };
    }
    try {
      final map = await freyaPlatformChannel
          .invokeMapMethod<String, dynamic>('getPermissionStatus')
          .timeout(const Duration(seconds: 3));
      if (map != null) return map;
    } on MissingPluginException {
      // 兼容旧宿主仅实现 getPlatformFreyaContext 的场景。
    } on PlatformException {
      // 回退到基础通道。
    } on TimeoutException {
      // 回退到基础通道。
    }
    final fallback = await fetchPlatformFreyaContext();
    if (fallback == null) return null;
    final hasStorage = fallback['hasStoragePermission'] == true;
    return <String, dynamic>{
      'platform': 'android',
      'sdkInt': fallback['sdkInt'],
      'freyaRoot': fallback['freyaRoot'],
      'allFilesAccess': hasStorage,
      'storage': hasStorage,
    };
  }

  Future<void> _refreshStatus({required bool syncFreya}) async {
    if (mounted) {
      setState(() => _loading = true);
    }
    final previousAllFiles = _status?['allFilesAccess'] == true;
    final next = await _fetchStatus();
    if (!mounted) return;
    setState(() {
      _status = next;
      _loading = false;
    });
    final nowAllFiles = next?['allFilesAccess'] == true;
    if (syncFreya && nowAllFiles) {
      try {
        await prepareFreyaRossiStorage(forceRefresh: true);
      } catch (_) {}
      if (mounted && !previousAllFiles) {
        showSuccessToast(
          _tr(
            context,
            '已获取所有文件访问权限，共享存储已刷新',
            'All Files Access granted and shared storage refreshed',
          ),
        );
      }
    } else if (syncFreya &&
        _lastRequestedKey == 'allFilesAccess' &&
        !nowAllFiles &&
        mounted) {
      showSuccessToast(
        _tr(
          context,
          '尚未授予所有文件访问权限，可随时再次点击申请',
          'All Files Access is still not granted. You can request it again anytime.',
        ),
      );
    }
  }

  Future<void> _requestPermission(String permission) async {
    _lastRequestedKey = permission;
    _awaitingReturn = true;
    bool launched = false;
    if (widget.permissionRequester != null) {
      launched = await widget.permissionRequester!(permission);
    } else if (_isAndroid) {
      try {
        launched =
            await freyaPlatformChannel
                .invokeMethod<bool>('requestPermission', <String, dynamic>{
                  'permission': permission,
                })
                .timeout(const Duration(seconds: 3)) ??
            false;
      } on MissingPluginException {
        if (permission == 'allFilesAccess') {
          launched = await requestAndroidAllFilesAccess();
        }
      } catch (_) {
        if (permission == 'allFilesAccess') {
          launched = await requestAndroidAllFilesAccess();
        }
      }
    }
    if (!mounted) return;
    if (!launched && _isAndroid) {
      _awaitingReturn = false;
      showSuccessToast(
        _tr(
          context,
          '无法自动打开系统权限页，请手动前往系统设置',
          'Could not open system permission settings automatically',
        ),
      );
    }
  }

  Widget _statusChip(BuildContext context, bool? granted) {
    final scheme = Theme.of(context).colorScheme;
    final isGranted = granted == true;
    final isUnknown = granted == null;
    final bg = isGranted
        ? scheme.primaryContainer
        : isUnknown
        ? scheme.surfaceContainerHighest
        : scheme.errorContainer;
    final fg = isGranted
        ? scheme.onPrimaryContainer
        : isUnknown
        ? scheme.onSurfaceVariant
        : scheme.onErrorContainer;
    final label = !_isAndroid
        ? _tr(context, '无需申请', 'Not Required')
        : isGranted
        ? _tr(context, '已授予', 'Granted')
        : isUnknown
        ? _tr(context, '未知', 'Unknown')
        : _tr(context, '未授予', 'Not Granted');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _permissionTile(
    BuildContext context, {
    required String permissionKey,
    required Glyph icon,
    required String title,
    required String subtitle,
    required bool? granted,
  }) {
    final isGranted = granted == true;
    return ListTile(
      key: ValueKey('rossi_permission_tile_$permissionKey'),
      leading: GlyphIcon(icon),
      title: Row(
        children: [
          Expanded(child: Text(title)),
          const SizedBox(width: 8),
          _statusChip(context, granted),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(subtitle),
      ),
      trailing: _isAndroid
          ? CalmButton(
              key: ValueKey('rossi_permission_btn_$permissionKey'),
              label: isGranted
                  ? _tr(context, '管理', 'Manage')
                  : _tr(context, '申请权限', 'Grant'),
              variant: isGranted
                  ? CalmButtonVariant.tonal
                  : CalmButtonVariant.primary,
              onPressed: _loading
                  ? null
                  : () => _requestPermission(permissionKey),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final freyaRoot =
        (status?['freyaRoot'] as String?) ??
        freyaHostRoot(Platform.operatingSystem, Platform.environment) ??
        '/storage/emulated/0/.freya';

    final allFiles = status?['allFilesAccess'] as bool?;
    final notifications = status?['notifications'] as bool?;
    final storage = status?['storage'] as bool?;
    final battery = status?['batteryOptimization'] as bool?;
    final installPackages = status?['installPackages'] as bool?;

    final coreItems = [allFiles, notifications, storage, battery, installPackages];
    final knownCount = coreItems.where((e) => e != null).length;
    final grantedCount = coreItems.where((e) => e == true).length;

    return SettingPageShell(
      title: _tr(context, '权限中心', 'Permission Center'),
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          SettingSectionCard(
            children: [
              ListTile(
                leading: const GlyphIcon(AppGlyphs.shield),
                title: Text(
                  _isAndroid
                      ? _tr(
                          context,
                          'Android 权限状态总览（已授予 $grantedCount/${knownCount == 0 ? 5 : knownCount}）',
                          'Android Permissions ($grantedCount/${knownCount == 0 ? 5 : knownCount} Granted)',
                        )
                      : _tr(
                          context,
                          '当前平台无需额外申请 Android 运行时权限',
                          'No Android runtime permissions required on this platform',
                        ),
                ),
                subtitle: Text(
                  _tr(
                    context,
                    '共享目录：$freyaRoot\n覆盖安装或跳过首启弹窗后，可在此随时主动重新申请。',
                    'Shared root: $freyaRoot\nYou can proactively re-request skipped or revoked permissions anytime.',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    CalmButton(
                      key: const ValueKey('rossi_permission_refresh_btn'),
                      label: _tr(context, '刷新状态', 'Refresh'),
                      variant: CalmButtonVariant.tonal,
                      onPressed: _loading
                          ? null
                          : () => _refreshStatus(syncFreya: true),
                    ),
                    if (_isAndroid)
                      CalmButton(
                        key: const ValueKey('rossi_permission_app_settings_btn'),
                        label: _tr(context, '打开系统应用设置', 'System App Settings'),
                        variant: CalmButtonVariant.tonal,
                        onPressed: _loading
                            ? null
                            : () => _requestPermission('appSettings'),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingSectionCard(
            title: _tr(context, '存储与文件访问', 'Storage & File Access'),
            icon: AppGlyphs.folder,
            children: [
              _permissionTile(
                context,
                permissionKey: 'allFilesAccess',
                icon: AppGlyphs.storage,
                title: _tr(
                  context,
                  '所有文件访问权限 (All Files Access)',
                  'All Files Access',
                ),
                subtitle: _tr(
                  context,
                  '读写 $freyaRoot 共享目录、本地漫画库，并与 Venire / Ptilo 互通配置与数据库。',
                  'Read/write $freyaRoot shared root, local library, and sync data with Venire / Ptilo.',
                ),
                granted: allFiles,
              ),
              _permissionTile(
                context,
                permissionKey: 'storage',
                icon: AppGlyphs.photos,
                title: _tr(context, '媒体与存储权限', 'Media & Storage'),
                subtitle: _tr(
                  context,
                  '保存图片、导出漫画包与访问本地媒体目录。',
                  'Save images, export archives, and access local media directories.',
                ),
                granted: storage,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingSectionCard(
            title: _tr(context, '系统与后台运行', 'System & Background'),
            icon: AppGlyphs.settings,
            children: [
              _permissionTile(
                context,
                permissionKey: 'notifications',
                icon: AppGlyphs.bell,
                title: _tr(context, '通知权限', 'Notifications'),
                subtitle: _tr(
                  context,
                  '用于下载进度通知、追更提醒与后台同步状态提示。',
                  'Download progress notifications, follow alerts, and sync status.',
                ),
                granted: notifications,
              ),
              _permissionTile(
                context,
                permissionKey: 'batteryOptimization',
                icon: AppGlyphs.speed,
                title: _tr(context, '忽略电池优化', 'Ignore Battery Optimizations'),
                subtitle: _tr(
                  context,
                  '避免批量下载与后台同步在息屏时被系统中断。',
                  'Prevent Android from killing background downloads and sync.',
                ),
                granted: battery,
              ),
              _permissionTile(
                context,
                permissionKey: 'installPackages',
                icon: AppGlyphs.download,
                title: _tr(context, '安装未知应用', 'Install Unknown Apps'),
                subtitle: _tr(
                  context,
                  '允许应用内检查更新后直接拉起 APK 安装器。',
                  'Allow in-app update installer to launch APK installation.',
                ),
                granted: installPackages,
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
