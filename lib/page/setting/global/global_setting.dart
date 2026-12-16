import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

@RoutePage()
class GlobalSettingPage extends ConsumerStatefulWidget {
  const GlobalSettingPage({super.key, this.showServerEntriesOverride});

  /// 测试覆盖是否展示 C/S 与服务端下载入口；为空时按 [shouldExposeClientServerEntry] 判定。
  final bool? showServerEntriesOverride;

  @override
  ConsumerState<GlobalSettingPage> createState() => _GlobalSettingPageState();
}

class _GlobalSettingPageState extends ConsumerState<GlobalSettingPage> {
  late final Future<bool> _realSrAvailable;

  @override
  void initState() {
    super.initState();
    _realSrAvailable = RealSrSuperResolution.isDeviceSupported;
  }

  Future<void> _openSubPage(PageRouteInfo route) async {
    await context.pushRoute(route);
    if (mounted) setState(() {});
  }

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => t.common.followSystem,
      ThemeMode.light => t.common.lightMode,
      ThemeMode.dark => t.common.darkMode,
    };
  }

  String _languageLabel(GlobalSettingState state) {
    if (state.localeFollowsSystem) return t.settings.followSystemLanguage;
    for (final appLocale in AppLocale.values) {
      if (I18nHelper.toFlutterLocale(appLocale) == state.locale) {
        return I18nHelper.displayName(appLocale);
      }
    }
    return state.locale.toLanguageTag();
  }

  /// 把若干入口行塞进一张零内边距 CalmCard，行间用细分割线。
  Widget _categoryCard(List<Widget> tiles) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: settingCardGroup(tiles),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(globalSettingNotifierProvider);

    return SettingPageShell(
      title: t.settings.globalTitle,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          FutureBuilder<bool>(
            future: _realSrAvailable,
            builder: (context, snapshot) {
              final realSrAvailable = snapshot.data == true;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  settingSectionTitle(
                    context,
                    t.settings.sectionDisplayAndReading,
                    icon: Icons.palette_outlined,
                  ),
                  _categoryCard([
                    settingCategoryTile(
                      icon: Icons.palette_outlined,
                      title: t.settings.appearance,
                      subtitle:
                          '${_languageLabel(state)} · ${_themeLabel(state.themeMode)}',
                      onTap: () => _openSubPage(const AppearanceSettingRoute()),
                    ),
                    settingCategoryTile(
                      icon: Icons.menu_book_outlined,
                      title: t.reader.settings,
                      subtitle:
                          '${t.reader.readingMode} · ${t.reader.doubleTapAction}',
                      onTap: () => showReaderSettingsSheet(context),
                    ),
                    if (realSrAvailable)
                      settingCategoryTile(
                        icon: Icons.auto_fix_high_outlined,
                        title: t.settings.realSr,
                        subtitle:
                            '${t.realSr.autoUpscale} · ${t.realSr.modelManagementSection}',
                        onTap: () => _openSubPage(const RealSrSettingRoute()),
                      ),
                    // 墨水屏刷新依赖原生平台通道，浏览器里没有对应能力。
                    if (!isWeb)
                      settingCategoryTile(
                        icon: Icons.tablet_mac_outlined,
                        title: t.settings.eink,
                        subtitle: state.eInkSetting.enabled
                            ? '${t.settings.einkEnabled} · ${state.eInkSetting.refreshMode.label}'
                            : t.settings.einkSubtitle,
                        onTap: () => _openSubPage(const EInkSettingRoute()),
                      ),
                  ]),
                ],
              );
            },
          ),
          settingSectionTitle(
            context,
            t.settings.sectionGeneralAndNetwork,
            icon: Icons.tune_outlined,
          ),
          _categoryCard([
            settingCategoryTile(
              icon: Icons.collections_bookmark_outlined,
              title: t.settings.bookshelf,
              subtitle: t.settings.bookshelfSubtitle,
              onTap: () => _openSubPage(const BookshelfSettingRoute()),
            ),
            settingCategoryTile(
              icon: Icons.settings_outlined,
              title: t.settings.appBehavior,
              subtitle: '${t.settings.splashPage} · ${t.settings.appLock}',
              onTap: () => _openSubPage(const AppBehaviorSettingRoute()),
            ),
            settingCategoryTile(
              icon: Icons.tune_outlined,
              title: t.settings.contentAndNetwork,
              subtitle: '${t.settings.maskedKeywords} · ${t.settings.proxy}',
              onTap: () => _openSubPage(const ContentNetworkSettingRoute()),
            ),
          ]),
          settingSectionTitle(
            context,
            t.settings.sectionDataAndStorage,
            icon: Icons.storage_outlined,
          ),
          _categoryCard([
            settingCategoryTile(
              icon: Icons.storage_outlined,
              title: t.settings.storage,
              subtitle: '${t.settings.cache} · ${t.settings.dataBackup}',
              onTap: () => _openSubPage(const StorageSettingRoute()),
            ),
          ]),
          // 因精力问题，Web / 服务端 C/S 模式目前暂停推进，非开发模式下隐藏此入口。
          if (widget.showServerEntriesOverride ??
              shouldExposeClientServerEntry(
                isDebug: kDebugMode,
                isWeb: isWeb,
                isServerMode: AppClientModeStore.isServerMode,
              )) ...[
            settingSectionTitle(
              context,
              t.settings.sectionRemoteDownload,
              icon: Icons.cloud_download_outlined,
            ),
            _categoryCard([
              settingCategoryTile(
                icon: Icons.devices_other_outlined,
                title: t.settings.clientModeTitle,
                subtitle: AppClientModeStore.isServerMode
                    ? t.settings.clientModeServer
                    : t.settings.clientModeLocal,
                onTap: () => _openSubPage(ClientModeSettingRoute()),
              ),
              serverUrlEdit(context, ref, state),
              ServerConnectionTestTile(
                serverUrl: AppClientModeStore.serverUrl.isNotEmpty
                    ? AppClientModeStore.serverUrl
                    : state.serverUrl,
              ),
              // 完整 C/S 模式全量走服务端，没有「下载落盘目标」这个选择。
              if (!AppClientModeStore.isServerMode)
                downloadTargetTile(
                  context,
                  state,
                  ref.read(globalSettingNotifierProvider.notifier),
                ),
            ]),
          ],
          settingSectionTitle(
            context,
            t.settings.sectionAdvanced,
            icon: Icons.bug_report_outlined,
          ),
          _categoryCard([
            settingCategoryTile(
              icon: Icons.bug_report_outlined,
              title: t.settings.debug,
              subtitle: '${t.settings.logAddress} · ${t.settings.memoryDebug}',
              onTap: () => _openSubPage(const DebugSettingRoute()),
            ),
          ]),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
