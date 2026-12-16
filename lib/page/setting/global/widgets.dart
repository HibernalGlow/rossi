import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/util/network/proxy_setting.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/toast.dart';

Widget changeThemeColor(BuildContext context) {
  return settingActionTile(
    icon: Icons.palette_outlined,
    title: t.settings.themeColor,
    subtitle: t.settings.themeColorSubtitle,
    onTap: () {
      AutoRouter.of(context).push(const ThemeColorRoute());
    },
  );
}

Widget proxyToggle(
  BuildContext context, {
  required bool enabled,
  required ProxyType type,
  required String currentProxy,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      settingSwitchTile(
        icon: Icons.router_outlined,
        title: t.settings.proxy,
        subtitle: t.settings.proxyEnabledSubtitle,
        value: enabled,
        onChanged: (value) async {
          final globalSettingCubit = context.read<GlobalSettingCubit>();
          final next = globalSettingCubit.state.proxySetting.copyWith(
            enabled: value,
          );
          globalSettingCubit.updateState(
            (current) => current.copyWith(proxySetting: next),
          );
          applyProxySetting(next);
          showSuccessToast(t.common.settingSaved);
        },
      ),
      if (enabled) proxyTypeEdit(context, type),
      if (enabled) proxyAddressEdit(context, currentProxy),
    ],
  );
}

Widget proxyTypeEdit(BuildContext context, ProxyType type) {
  final items = <ProxyType, String>{
    ProxyType.http: t.settings.proxyTypeHttp,
    ProxyType.socks5: t.settings.proxyTypeSocks5,
  };
  return CalmListTile(
    leading: settingTileIcon(Icons.lan_outlined),
    title: t.settings.proxyType,
    subtitle: t.settings.proxyTypeSubtitle,
    trailing: FluentDropdown<ProxyType>(
      value: type,
      displayValue: items[type]!,
      items: items,
      onChanged: (ProxyType value) {
        if (value == type) return;
        final globalSettingCubit = context.read<GlobalSettingCubit>();
        final next = globalSettingCubit.state.proxySetting.copyWith(
          type: value,
        );
        globalSettingCubit.updateState(
          (current) => current.copyWith(proxySetting: next),
        );
        applyProxySetting(next);
        showSuccessToast(t.common.settingSaved);
      },
    ),
  );
}

Widget proxyAddressEdit(BuildContext context, String currentProxy) {
  return settingActionTile(
    icon: Icons.link_outlined,
    title: t.settings.proxyAddress,
    subtitle: currentProxy.isEmpty
        ? t.settings.proxySubtitle
        : t.settings.proxyCurrent(currentProxy: currentProxy),
    onTap: () async {
      final globalSettingCubit = context.read<GlobalSettingCubit>();
      final controller = TextEditingController(text: currentProxy);

      final result = await showCalmDialog<String>(
        context,
        title: t.settings.proxyAddress,
        subtitle: t.settings.proxySubtitle,
        icon: Icons.link_outlined,
        bodyBuilder: (dialogContext) => CalmTextField(
          controller: controller,
          hintText: t.settings.proxyHint,
          prefixIcon: Icons.link_rounded,
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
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
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
          ),
        ],
      );

      if (!context.mounted) {
        controller.dispose();
        return;
      }

      if (result != null && result != currentProxy) {
        final next = globalSettingCubit.state.proxySetting.copyWith(
          address: result,
        );
        globalSettingCubit.updateState(
          (current) => current.copyWith(proxySetting: next),
        );
        applyProxySetting(next);
        showSuccessToast(t.common.settingSaved);
      }
      controller.dispose();
    },
  );
}

Widget webdavSync(BuildContext context, SyncServiceType syncServiceType) {
  final title = switch (syncServiceType) {
    SyncServiceType.none => t.settings.syncConfig,
    _ => t.webdavSync.serviceTitle(
      service: switch (syncServiceType) {
        SyncServiceType.webdav => t.settings.syncServiceWebdav,
        SyncServiceType.s3 => t.settings.syncServiceS3,
        SyncServiceType.none => '',
      },
    ),
  };

  return settingActionTile(
    icon: Icons.cloud_outlined,
    title: title,
    subtitle: t.settings.syncConfigSubtitle,
    onTap: () {
      AutoRouter.of(context).push(const WebDavSyncRoute());
    },
  );
}

typedef _KeywordListSelector = List<String> Function(GlobalSettingState state);
typedef _KeywordListUpdater = GlobalSettingState Function(
  GlobalSettingState state,
  List<String> keywords,
);

Widget editMaskedKeywords(BuildContext context) {
  return _keywordManagementTile(
    context,
    icon: Icons.shield_outlined,
    title: t.settings.maskedKeywords,
    subtitle: t.settings.maskedKeywordsSubtitle,
    emptyText: t.settings.maskedKeywordsEmpty,
    inputHint: t.settings.maskedKeywordsInputHint,
    readKeywords: (state) => state.maskedKeywords,
    writeKeywords: (state, keywords) =>
        state.copyWith(maskedKeywords: keywords),
  );
}

Widget editMaskedCommentKeywords(BuildContext context) {
  return _keywordManagementTile(
    context,
    icon: Icons.comment_outlined,
    title: t.settings.maskedCommentKeywords,
    subtitle: t.settings.maskedCommentKeywordsSubtitle,
    emptyText: t.settings.maskedCommentKeywordsEmpty,
    inputHint: t.settings.maskedCommentKeywordsInputHint,
    readKeywords: (state) => state.maskedCommentKeywords,
    writeKeywords: (state, keywords) =>
        state.copyWith(maskedCommentKeywords: keywords),
  );
}

Widget _keywordManagementTile(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
  required String emptyText,
  required String inputHint,
  required _KeywordListSelector readKeywords,
  required _KeywordListUpdater writeKeywords,
}) {
  return settingActionTile(
    icon: icon,
    title: title,
    subtitle: subtitle,
    onTap: () {
      showCalmDialog<void>(
        context,
        title: title,
        subtitle: subtitle,
        icon: icon,
        bodyBuilder: (dialogContext) => _KeywordManagementDialog(
          emptyText: emptyText,
          inputHint: inputHint,
          readKeywords: readKeywords,
          writeKeywords: writeKeywords,
        ),
      );
    },
  );
}

/// 关键词管理弹窗主体（CalmUI 胶囊标签 + 输入框 + 圆形加号按钮）。
class _KeywordManagementDialog extends StatefulWidget {
  const _KeywordManagementDialog({
    required this.emptyText,
    required this.inputHint,
    required this.readKeywords,
    required this.writeKeywords,
  });

  final String emptyText;
  final String inputHint;
  final _KeywordListSelector readKeywords;
  final _KeywordListUpdater writeKeywords;

  @override
  State<_KeywordManagementDialog> createState() =>
      _KeywordManagementDialogState();
}

class _KeywordManagementDialogState extends State<_KeywordManagementDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final globalSettingCubit = context.read<GlobalSettingCubit>();

    return BlocBuilder<GlobalSettingCubit, GlobalSettingState>(
      builder: (context, state) {
        final keywords = widget.readKeywords(state);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 96, maxHeight: 240),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SingleChildScrollView(
                child: keywords.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Text(
                            widget.emptyText,
                            style: TextStyle(
                              fontSize: m.bodyCompact,
                              color: c.text3,
                            ),
                          ),
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(keywords.length, (index) {
                          return CalmInputChip(
                            label: keywords[index],
                            onDeleted: () {
                              globalSettingCubit.updateState((current) {
                                final newList = List<String>.from(
                                  widget.readKeywords(current),
                                )..removeAt(index);
                                return widget.writeKeywords(current, newList);
                              });
                            },
                          );
                        }),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CalmTextField(
                    controller: _controller,
                    hintText: widget.inputHint,
                    prefixIcon: Icons.tag_rounded,
                    onSubmitted: (_) => _addKeyword(globalSettingCubit, state),
                  ),
                ),
                const SizedBox(width: 8),
                CalmIconButton(
                  icon: Icons.add_rounded,
                  tooltip: t.common.add,
                  selected: true,
                  onPressed: () => _addKeyword(globalSettingCubit, state),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _addKeyword(GlobalSettingCubit cubit, GlobalSettingState state) {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.readKeywords(state).contains(text)) {
      return;
    }
    cubit.updateState(
      (current) => widget.writeKeywords(current, [
        ...widget.readKeywords(current),
        text,
      ]),
    );
    _controller.clear();
  }
}

/// 只操作设备本地配置的服务器地址行（运行模式页使用）。
Widget serverUrlActionTile(
  BuildContext context, {
  required String serverUrl,
  required Future<void> Function(String normalized) onSaved,
}) {
  final url = AppClientModeStore.serverUrl.isNotEmpty
      ? AppClientModeStore.serverUrl
      : serverUrl.trim();
  return settingActionTile(
    icon: Icons.dns_outlined,
    title: t.settings.serverUrl,
    subtitle: url.isEmpty ? t.settings.serverUrlSubtitle : url,
    onTap: () async {
      final result = await promptServerUrl(context, current: url);
      if (result == null) return;
      await onSaved(result);
    },
  );
}

/// 服务器连通性测试行：调 `GET /api/v1/health`，成功显示版本与 schema 版本。
class ServerConnectionTestTile extends StatefulWidget {
  const ServerConnectionTestTile({
    super.key,
    required this.serverUrl,
    this.clientFactory,
  });

  final String serverUrl;

  /// 可注入的客户端构造器，widget 测试用它替换成假客户端。
  final BreezeServerClient Function(String baseUrl)? clientFactory;

  @override
  State<ServerConnectionTestTile> createState() =>
      _ServerConnectionTestTileState();
}

class _ServerConnectionTestTileState extends State<ServerConnectionTestTile> {
  bool _testing = false;
  String _result = '';

  Future<void> _test() async {
    if (_testing) return;
    final url = normalizeServerUrl(widget.serverUrl);
    if (url.isEmpty) {
      showErrorToast(t.settings.serverUrlEmpty);
      return;
    }
    setState(() {
      _testing = true;
      _result = t.settings.serverUrlTesting;
    });
    final client = (widget.clientFactory ?? _defaultClient)(url);
    try {
      final health = await client.health();
      final message = t.settings.serverUrlTestSuccess(
        version: health.version,
        schemaVersion: '${health.schemaVersion}',
      );
      if (!mounted) return;
      setState(() => _result = message);
      showSuccessToast(message);
    } catch (e) {
      final message = t.settings.serverUrlTestFailed(error: e.toString());
      if (!mounted) return;
      setState(() => _result = message);
      showErrorToast(message);
    } finally {
      client.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  static BreezeServerClient _defaultClient(String baseUrl) =>
      BreezeServerClient(
        baseUrl: baseUrl,
        requestTimeout: const Duration(seconds: 8),
      );

  @override
  Widget build(BuildContext context) {
    return settingActionTile(
      icon: Icons.wifi_tethering_outlined,
      title: t.settings.serverUrlTest,
      subtitle: _result.isEmpty ? t.settings.serverUrlSubtitle : _result,
      onTap: _testing ? null : _test,
      trailing: _testing
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : null,
    );
  }
}

// ---------------- 服务端运行时网络（GET / PUT /api/v1/runtime/network） ----------------

/// 注入用的服务端客户端解析器。
typedef ServerNetworkClientResolver = BreezeServerClient? Function();

/// 解析服务端客户端：返回 null 表示当前没有可用的服务端。
///
/// 已建立会话时复用会话客户端；否则用设备本地的 `serverUrl` 临时建一个，
/// 由调用方负责 `close()`；设置页里的服务端区块（网络 / DoH / 存储）共用它。
({BreezeServerClient client, bool owned})? resolveServerWidgetClient() {
  final session = ServerSession.instance;
  if (session.isConnected) {
    return (client: session.requireClient, owned: false);
  }
  final url = AppClientModeStore.serverUrl;
  if (url.isEmpty) return null;
  return (
    client: BreezeServerClient(
      baseUrl: url,
      requestTimeout: const Duration(seconds: 15),
    ),
    owned: true,
  );
}

Future<String?> promptServerUrl(
  BuildContext context, {
  String current = '',
}) async {
  final controller = TextEditingController(text: current);
  final error = ValueNotifier<String?>(null);
  final result = await showCalmDialog<String>(
    context,
    title: t.settings.serverUrl,
    subtitle: t.settings.serverUrlSubtitle,
    icon: Icons.dns_outlined,
    bodyBuilder: (dialogContext) => ValueListenableBuilder<String?>(
      valueListenable: error,
      builder: (context, errorText, _) => CalmTextField(
        controller: controller,
        hintText: t.settings.serverUrlHint,
        prefixIcon: Icons.link_rounded,
        errorText: errorText,
        onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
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
          final raw = controller.text.trim();
          final normalized = normalizeServerUrl(raw);
          if (raw.isNotEmpty && normalized.isEmpty) {
            error.value = t.settings.serverUrlInvalid;
            return;
          }
          Navigator.of(dialogContext).pop(normalized);
        },
      ),
    ],
  );
  controller.dispose();
  error.dispose();
  return result;
}

({BreezeServerClient client, bool owned})? _resolveNetworkClient(
  ServerNetworkClientResolver? resolver,
) {
  if (resolver != null) {
    final injected = resolver();
    if (injected == null) return null;
    return (client: injected, owned: false);
  }
  return resolveServerWidgetClient();
}

class ServerNetworkSection extends StatefulWidget {
  const ServerNetworkSection({super.key, this.clientResolver});

  /// 可注入的客户端解析器；widget 测试用它替换成假客户端。
  final ServerNetworkClientResolver? clientResolver;

  @override
  State<ServerNetworkSection> createState() => _ServerNetworkSectionState();
}

class _ServerNetworkSectionState extends State<ServerNetworkSection> {
  BreezeServerClient? _client;
  bool _owned = false;
  ServerRuntimeNetwork? _network;
  String _error = '';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_owned) _client?.close();
    super.dispose();
  }

  BreezeServerClient? _ensureClient() {
    if (_client != null) return _client;
    final handle = _resolveNetworkClient(widget.clientResolver);
    if (handle == null) return null;
    _client = handle.client;
    _owned = handle.owned;
    return _client;
  }

  Future<void> _load() async {
    final client = _ensureClient();
    if (client == null) {
      setState(() {
        _loading = false;
        _error = t.settings.serverNetworkUnavailable;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final network = await client.getRuntimeNetwork();
      if (!mounted) return;
      setState(() {
        _network = network;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = t.settings.serverNetworkLoadFailed(error: '$e');
        _loading = false;
      });
    }
  }

  Future<void> _apply(ServerRuntimeNetwork next) async {
    final client = _ensureClient();
    if (client == null || _saving) return;
    setState(() {
      _saving = true;
      _network = next;
    });
    try {
      final applied = await client.updateRuntimeNetwork(next);
      if (!mounted) return;
      setState(() => _network = applied);
      showSuccessToast(t.settings.serverNetworkSaved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = t.settings.serverNetworkLoadFailed(error: '$e'));
      showErrorToast(t.settings.serverNetworkLoadFailed(error: '$e'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return settingCardGroup([
        CalmListTile(
          leading: settingTileIcon(Icons.cloud_sync_outlined),
          title: t.settings.serverNetwork,
          subtitle: t.settings.serverNetworkSubtitle,
          trailing: const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ]);
    }

    final network = _network;
    if (network == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CalmStatusBanner(title: _error, tone: CalmTone.warning),
          const SizedBox(height: 8),
          settingActionTile(
            icon: Icons.refresh_rounded,
            title: t.settings.serverUrlTest,
            onTap: _load,
          ),
        ],
      );
    }

    return settingCardGroup([
      _proxyTile(network),
      _socks5Tile(network),
      settingCategoryTile(
        icon: Icons.dns_outlined,
        title: t.settings.doh,
        subtitle: network.dohEnabled
            ? t.settings.dohProviderCount(count: network.dohProviders.length)
            : t.common.disabled,
        onTap: () => AutoRouter.of(context).push(const DohSettingRoute()),
      ),
      settingSwitchTile(
        icon: Icons.verified_user_outlined,
        title: t.settings.serverNetworkTlsVerify,
        subtitle: t.settings.serverNetworkTlsVerifySubtitle,
        value: network.tlsVerify,
        onChanged: _saving
            ? null
            : (value) => _apply(network.copyWith(tlsVerify: value)),
      ),
      settingSwitchTile(
        icon: Icons.lan_outlined,
        title: t.settings.serverNetworkAllowPrivate,
        subtitle: t.settings.serverNetworkAllowPrivateSubtitle,
        value: network.allowPrivateNetwork,
        onChanged: _saving
            ? null
            : (value) => _apply(network.copyWith(allowPrivateNetwork: value)),
      ),
      settingSwitchTile(
        icon: Icons.block_outlined,
        title: t.settings.serverNetworkBlockedRequests,
        subtitle: t.settings.serverNetworkBlockedRequestsSubtitle,
        value: network.requestsBlocked,
        onChanged: _saving
            ? null
            : (value) => _apply(network.copyWith(requestsBlocked: value)),
      ),
    ]);
  }

  Widget _proxyTile(ServerRuntimeNetwork network) {
    return settingActionTile(
      icon: Icons.router_outlined,
      title: t.settings.serverNetworkProxy,
      subtitle: network.proxy.isEmpty
          ? t.settings.serverNetworkProxyHint
          : network.proxy,
      onTap: _saving
          ? null
          : () async {
              final value = await _promptProxy(
                context,
                title: t.settings.serverNetworkProxy,
                hint: t.settings.serverNetworkProxyHint,
                current: network.proxy,
              );
              if (value == null) return;
              await _apply(network.copyWith(proxy: value));
            },
    );
  }

  Widget _socks5Tile(ServerRuntimeNetwork network) {
    return settingActionTile(
      icon: Icons.vpn_lock_outlined,
      title: t.settings.serverNetworkSocks5,
      subtitle: network.socks5Proxy.isEmpty
          ? t.settings.serverNetworkSocks5Hint
          : network.socks5Proxy,
      onTap: _saving
          ? null
          : () async {
              final value = await _promptProxy(
                context,
                title: t.settings.serverNetworkSocks5,
                hint: t.settings.serverNetworkSocks5Hint,
                current: network.socks5Proxy,
              );
              if (value == null) return;
              await _apply(network.copyWith(socks5Proxy: value));
            },
    );
  }
}

/// 代理 / SOCKS5 地址输入对话框；返回 null 表示取消。
Future<String?> _promptProxy(
  BuildContext context, {
  required String title,
  required String hint,
  required String current,
}) async {
  final controller = TextEditingController(text: current);
  final result = await showCalmDialog<String>(
    context,
    title: title,
    subtitle: hint,
    icon: Icons.link_outlined,
    bodyBuilder: (dialogContext) => CalmTextField(
      controller: controller,
      hintText: hint,
      prefixIcon: Icons.link_rounded,
      onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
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
        onPressed: () =>
            Navigator.of(dialogContext).pop(controller.text.trim()),
      ),
    ],
  );
  controller.dispose();
  return result;
}
