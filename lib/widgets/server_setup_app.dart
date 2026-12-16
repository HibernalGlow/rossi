import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 服务器连接引导界面（Web 瘦客户端与原生 C/S 模式共用）。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器里没有本地 SQLite 与 QuickJS，所有数据与插件执行都在 `breeze-server`；
/// 因此地址缺失或连不上时不能进入正常应用，而是先让用户填一个可用的地址。
///
/// 原生 App 还有第二条退路：[onSwitchToLocal] 让用户直接切回纯本地模式，
/// 避免服务端离线时被锁在自己的应用外面。
///
/// 与 [DatabaseIncompatibleApp] 同为「独立最小 MaterialApp」：不依赖
/// BLoC、路由与业务层，只有地址输入 + 探活 + 保存。
class ServerSetupApp extends StatelessWidget {
  const ServerSetupApp({
    super.key,
    required this.onConnected,
    this.initialUrl = '',
    this.initialError = '',
    this.clientFactory,
    this.onSwitchToLocal,
  });

  /// 探活成功并保存地址后调用，由调用方重新执行一次启动流程。
  final Future<void> Function() onConnected;

  /// 预填的地址（一般是上次保存的值或当前页面同源地址）。
  final String initialUrl;

  /// 启动时失败的原因，第一次渲染就展示出来，避免用户不知道为什么要填地址。
  final String initialError;

  /// 可注入的客户端构造器，widget 测试用它替换成假客户端。
  final BreezeServerClient Function(String baseUrl)? clientFactory;

  /// 原生专用退路：切回纯本地模式并重新执行启动流程；Web 传 null（没有本地库）。
  final Future<void> Function()? onSwitchToLocal;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CalmTheme.build(brightness: Brightness.light),
      darkTheme: CalmTheme.build(brightness: Brightness.dark),
      home: _ServerSetupView(
        onConnected: onConnected,
        initialUrl: initialUrl,
        initialError: initialError,
        clientFactory: clientFactory,
        onSwitchToLocal: onSwitchToLocal,
      ),
    );
  }
}

class _ServerSetupView extends StatefulWidget {
  const _ServerSetupView({
    required this.onConnected,
    required this.initialUrl,
    required this.initialError,
    this.clientFactory,
    this.onSwitchToLocal,
  });

  final Future<void> Function() onConnected;
  final String initialUrl;
  final String initialError;
  final BreezeServerClient Function(String baseUrl)? clientFactory;
  final Future<void> Function()? onSwitchToLocal;

  @override
  State<_ServerSetupView> createState() => _ServerSetupViewState();
}

class _ServerSetupViewState extends State<_ServerSetupView> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialUrl,
  );
  late String _error = widget.initialError;
  bool _connecting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_connecting) return;
    final raw = _controller.text.trim();
    final normalized = normalizeServerUrl(raw);
    if (normalized.isEmpty) {
      setState(() => _error = t.settings.serverUrlInvalid);
      return;
    }

    setState(() {
      _connecting = true;
      _error = '';
    });

    final client =
        widget.clientFactory?.call(normalized) ??
        BreezeServerClient(
          baseUrl: normalized,
          requestTimeout: const Duration(seconds: 8),
        );
    try {
      final health = await client.health();
      if (!health.isOk) {
        setState(
          () => _error = t.settings.serverUrlTestFailed(
            error: 'status=${health.status}',
          ),
        );
        return;
      }
      await saveServerUrl(normalized);
      await widget.onConnected();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = t.settings.serverUrlTestFailed(error: '$e'));
    } finally {
      client.close();
      if (mounted) setState(() => _connecting = false);
    }
  }

  /// 切回纯本地模式（仅原生）。
  Future<void> _switchToLocal() async {
    final callback = widget.onSwitchToLocal;
    if (callback == null || _connecting) return;
    setState(() {
      _connecting = true;
      _error = '';
    });
    try {
      await callback();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = t.settings.serverUrlTestFailed(error: '$e'));
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  /// 页面由 `breeze-server --web-dir` 提供时，同源地址一般可以直接用。
  void _useSameOrigin() {
    final origin = sameOriginServerUrl();
    if (origin.isEmpty) return;
    _controller.text = origin;
    setState(() => _error = '');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final sameOrigin = sameOriginServerUrl();
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CalmEmptyState(
                    icon: Icons.dns_rounded,
                    title: t.settings.serverConnectTitle,
                    subtitle: widget.onSwitchToLocal == null
                        ? t.settings.serverConnectSubtitle
                        : '${t.settings.serverConnectSubtitle}\n'
                              '${t.settings.serverSwitchToLocalSubtitle}',
                  ),
                  const SizedBox(height: 18),
                  CalmTextField(
                    controller: _controller,
                    hintText: t.settings.serverUrlHint,
                    prefixIcon: Icons.link_rounded,
                    errorText: _error.isEmpty ? null : _error,
                    onSubmitted: (_) => _connect(),
                  ),
                  const SizedBox(height: 14),
                  CalmButton(
                    label: t.settings.serverConnectAction,
                    icon: Icons.login_rounded,
                    variant: CalmButtonVariant.primary,
                    expand: true,
                    loading: _connecting,
                    onPressed: _connecting ? null : _connect,
                  ),
                  if (sameOrigin.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    CalmButton(
                      label: sameOrigin,
                      icon: Icons.public_rounded,
                      variant: CalmButtonVariant.ghost,
                      expand: true,
                      onPressed: _connecting ? null : _useSameOrigin,
                    ),
                  ],
                  if (widget.onSwitchToLocal != null) ...[
                    const SizedBox(height: 10),
                    CalmButton(
                      label: t.settings.serverSwitchToLocal,
                      icon: Icons.offline_bolt_outlined,
                      variant: CalmButtonVariant.ghost,
                      expand: true,
                      onPressed: _connecting ? null : _switchToLocal,
                    ),
                  ],
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    CalmStatusBanner(title: _error, tone: CalmTone.warning),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
