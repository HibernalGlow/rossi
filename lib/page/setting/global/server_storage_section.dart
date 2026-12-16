/// 服务端存储占用区块（`GET /api/v1/storage/stats`）。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 完整 C/S 模式下数据在 `breeze-server`：存储页与缓存页都用这一块展示服务端
/// 的缓存 / 下载 / 数据库占用，并提供「清理服务端缓存」动作。清理只删服务端的
/// 缓存与临时目录，下载资产与数据库不受影响。
library;

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/widgets/toast.dart';

/// 服务端客户端解析器；返回 null 表示当前没有可用的服务端。
typedef ServerStorageClientResolver = BreezeServerClient? Function();

/// 区块里要展示的字段。
enum ServerStorageField { cache, downloads, database, total }

/// 服务端存储 / 缓存区块。
///
/// [clientResolver] 供 widget 测试注入假客户端；不注入时优先复用
/// [ServerSession] 的已连接客户端。
class ServerStorageSection extends StatefulWidget {
  const ServerStorageSection({
    super.key,
    this.clientResolver,
    this.fields = const [
      ServerStorageField.cache,
      ServerStorageField.downloads,
      ServerStorageField.database,
      ServerStorageField.total,
    ],
    this.showClearAction = true,
  });

  final ServerStorageClientResolver? clientResolver;
  final List<ServerStorageField> fields;

  /// 是否展示「清理服务端缓存」条目。
  final bool showClearAction;

  @override
  State<ServerStorageSection> createState() => _ServerStorageSectionState();
}

class _ServerStorageSectionState extends State<ServerStorageSection> {
  ServerStorageStats? _stats;
  String _error = '';
  bool _loading = true;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // 重试时重新进入加载态（首次由 initState 调用，_loading 已是 true）。
    if (mounted && !_loading) {
      setState(() => _loading = true);
    }
    BreezeServerClient? client;
    var owned = false;
    try {
      final resolved = _resolveClient();
      if (resolved == null) {
        if (!mounted) return;
        setState(() {
          _error = '';
          _loading = false;
        });
        return;
      }
      client = resolved.client;
      owned = resolved.owned;
      final stats = await client.getStorageStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _error = '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    } finally {
      if (owned) client?.close();
    }
  }

  ({BreezeServerClient client, bool owned})? _resolveClient() {
    final injected = widget.clientResolver?.call();
    if (injected != null) return (client: injected, owned: false);
    return resolveServerWidgetClient();
  }

  Future<void> _clearCache() async {
    if (_clearing) return;
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.settings.serverStorageClear,
      icon: Icons.delete_sweep_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.settings.serverStorageClearSubtitle,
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
          label: t.common.ok,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed != true || !mounted) return;

    setState(() => _clearing = true);
    BreezeServerClient? client;
    var owned = false;
    try {
      final resolved = _resolveClient();
      if (resolved == null) {
        showErrorToast(t.settings.serverStorageUnavailable);
        return;
      }
      client = resolved.client;
      owned = resolved.owned;
      final result = await client.clearServerCache();
      if (!mounted) return;
      showSuccessToast(
        t.settings.serverStorageCleared(
          size: formatServerStorageSize(result.clearedBytes),
        ),
      );
      await _load();
    } catch (e) {
      if (mounted) {
        showErrorToast(t.settings.serverStorageClearFailed(error: '$e'));
      }
    } finally {
      if (owned) client?.close();
      if (mounted) setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.fields.isEmpty) return const SizedBox.shrink();

    // 还没拿到数据：加载中只给一行提示，失败只给一条横幅，避免每行都重复报错。
    final stats = _stats;
    if (stats == null) {
      if (_loading) {
        return settingCardGroup([
          CalmListTile(
            leading: settingTileIcon(Icons.cloud_outlined),
            title: t.settings.serverStorage,
            subtitle: t.cache.calculating,
            trailing: const CalmLoading(size: 16),
          ),
        ]);
      }
      return CalmStatusBanner(
        title: _error.isEmpty
            ? t.settings.serverStorageUnavailable
            : t.settings.serverStorageLoadFailed(error: _error),
        tone: CalmTone.warning,
        trailing: CalmIconButton(
          icon: Icons.refresh_rounded,
          tooltip: t.settings.serverStorageRefresh,
          onPressed: _load,
        ),
      );
    }

    final tiles = <Widget>[
      for (final field in widget.fields)
        CalmListTile(
          leading: settingTileIcon(_iconOf(field)),
          title: _titleOf(field),
          subtitle: formatServerStorageSize(_valueOf(stats, field)),
          trailing: field == widget.fields.first
              ? CalmIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: t.settings.serverStorageRefresh,
                  onPressed: _loading ? null : _load,
                )
              : null,
        ),
    ];
    if (widget.showClearAction) {
      tiles.add(
        CalmListTile(
          leading: settingTileIcon(Icons.cleaning_services_outlined),
          title: t.settings.serverStorageClear,
          subtitle: t.settings.serverStorageClearSubtitle,
          trailing: CalmButton(
            label: t.cache.clear,
            icon: Icons.delete_outline_rounded,
            variant: CalmButtonVariant.tonal,
            size: CalmButtonSize.xs,
            onPressed: _clearing ? null : _clearCache,
          ),
        ),
      );
    }
    return settingCardGroup(tiles);
  }

  static IconData _iconOf(ServerStorageField field) => switch (field) {
    ServerStorageField.cache => Icons.bolt_outlined,
    ServerStorageField.downloads => Icons.download_outlined,
    ServerStorageField.database => Icons.table_chart_outlined,
    ServerStorageField.total => Icons.storage_outlined,
  };

  static String _titleOf(ServerStorageField field) => switch (field) {
    ServerStorageField.cache => t.settings.serverStorageCache,
    ServerStorageField.downloads => t.settings.serverStorageDownloads,
    ServerStorageField.database => t.settings.serverStorageDatabase,
    ServerStorageField.total => t.settings.serverStorageTotal,
  };

  static int _valueOf(ServerStorageStats stats, ServerStorageField field) =>
      switch (field) {
        ServerStorageField.cache => stats.cacheBytes,
        ServerStorageField.downloads => stats.downloadsBytes,
        ServerStorageField.database => stats.databaseBytes,
        ServerStorageField.total => stats.totalBytes,
      };
}

/// 字节数转人类可读文本（与本地缓存页的格式保持一致）。
String formatServerStorageSize(int bytes) {
  if (bytes <= 0) return '0 B';
  const gb = 1 << 30;
  const mb = 1 << 20;
  const kb = 1 << 10;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} MB';
  if (bytes >= kb) return '${(bytes / kb).toStringAsFixed(1)} KB';
  return '$bytes B';
}
