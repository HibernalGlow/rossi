import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/toast.dart';

/// 运行模式与服务器连接。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 模式与服务端地址存在 `SharedPreferences`（设备本地），**不**进 SQLite：
/// 启动时要在打开数据库之前就读到它。切换后需要重启应用才生效，
/// 页内给出明确提示，[onRebootstrap] 允许宿主注入「原地重启」。
@RoutePage()
class ClientModeSettingPage extends StatefulWidget {
  const ClientModeSettingPage({super.key, this.onRebootstrap});

  /// 应用内重启回调；为空时只提示用户手动重启。
  final Future<void> Function()? onRebootstrap;

  @override
  State<ClientModeSettingPage> createState() => _ClientModeSettingPageState();
}

class _ClientModeSettingPageState extends State<ClientModeSettingPage> {
  AppClientSetting? _setting;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final setting = await AppClientModeStore.load();
    if (!mounted) return;
    setState(() {
      _setting = setting;
      _dirty = false;
    });
  }

  String _modeLabel() => AppClientModeStore.isServerMode
      ? t.settings.clientModeServer
      : t.settings.clientModeLocal;

  Future<void> _changeMode(AppClientMode mode) async {
    final current = _setting;
    if (current == null || current.mode == mode) return;
    final saved = await AppClientModeStore.save(current.copyWith(mode: mode));
    if (!mounted) return;
    setState(() {
      _setting = saved;
      _dirty = true;
    });
    showSuccessToast(t.settings.clientModeSwitched);
    await _promptRestart();
  }

  Future<void> _changeServerUrl(String raw) async {
    final saved = await AppClientModeStore.saveServerUrl(raw);
    if (!mounted) return;
    setState(() {
      _setting = saved;
      _dirty = true;
    });
    showSuccessToast(t.common.settingSaved);
    await _promptRestart();
  }

  Future<void> _promptRestart() async {
    if (!mounted) return;
    final rebootstrap = widget.onRebootstrap;
    final restart = await showCalmDialog<bool>(
      context,
      title: t.settings.clientModeRestartTitle,
      subtitle: t.settings.clientModeRestartBody,
      icon: Icons.restart_alt_rounded,
      bodyBuilder: (dialogContext) =>
          CalmStatusBanner(title: t.settings.clientModeRestartBody),
      actionsBuilder: (dialogContext) => [
        if (rebootstrap == null)
          CalmButton(
            label: t.common.ok,
            variant: CalmButtonVariant.primary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          )
        else ...[
          CalmButton(
            label: t.settings.clientModeRestartLater,
            variant: CalmButtonVariant.ghost,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CalmButton(
            label: t.settings.clientModeRestartNow,
            variant: CalmButtonVariant.primary,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ],
    );
    if (restart == true && rebootstrap != null) {
      await rebootstrap();
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = _setting;
    return SettingPageShell(
      title: t.settings.clientModeTitle,
      child: setting == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: kSettingPagePadding,
              children: [
                settingSectionTitle(
                  context,
                  t.settings.clientMode,
                  icon: Icons.devices_other_outlined,
                ),
                if (isWeb)
                  CalmStatusBanner(
                    title: t.settings.clientModeWebForced,
                    tone: CalmTone.info,
                  )
                else
                  _modeCard(setting),
                const SizedBox(height: 8),
                CalmStatusBanner(
                  title: t.settings.clientModeCurrent(mode: _modeLabel()),
                  tone: CalmTone.info,
                ),
                if (AppClientModeStore.isServerMode) ...[
                  settingSectionTitle(
                    context,
                    t.settings.serverUrl,
                    icon: Icons.dns_outlined,
                  ),
                  settingCardGroup([
                    serverUrlActionTile(
                      context,
                      serverUrl: AppClientModeStore.serverUrl,
                      onSaved: _changeServerUrl,
                    ),
                    ServerConnectionTestTile(
                      serverUrl: AppClientModeStore.serverUrl,
                    ),
                  ]),
                ],
                if (_dirty) ...[
                  const SizedBox(height: 12),
                  CalmStatusBanner(
                    title: t.settings.clientModeRestartBody,
                    tone: CalmTone.warning,
                  ),
                ],
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  Widget _modeCard(AppClientSetting setting) {
    final items = <AppClientMode, String>{
      AppClientMode.local: t.settings.clientModeLocal,
      AppClientMode.server: t.settings.clientModeServer,
    };
    return settingCardGroup([
      CalmListTile(
        leading: settingTileIcon(Icons.memory_outlined),
        title: t.settings.clientMode,
        subtitle: setting.mode == AppClientMode.server
            ? t.settings.clientModeServerDesc
            : t.settings.clientModeLocalDesc,
        trailing: FluentDropdown<AppClientMode>(
          value: setting.mode,
          displayValue: items[setting.mode]!,
          items: items,
          onChanged: (AppClientMode value) => _changeMode(value),
        ),
      ),
    ]);
  }
}
