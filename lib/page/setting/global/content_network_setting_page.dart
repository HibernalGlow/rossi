import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/util/network/network_policy.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';

@RoutePage()
class ContentNetworkSettingPage extends ConsumerWidget {
  const ContentNetworkSettingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(globalSettingNotifierProvider);
    final notifier = ref.read(globalSettingNotifierProvider.notifier);
    // 浏览器由自身管理网络：本机代理 / DoH / 内网策略在 Web 上没有意义，
    // 只有「服务端网络」可配置。原生在纯本地模式保持原有 UI。
    final serverBacked = AppClientModeStore.isServerMode;

    return SettingPageShell(
      title: t.settings.contentAndNetwork,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          settingSectionTitle(
            context,
            t.settings.content,
            icon: Icons.filter_alt_outlined,
          ),
          settingCardGroup([
            editMaskedKeywords(context),
            editMaskedCommentKeywords(context),
            if (state.showSearchBookmark)
              _searchBookmarkProbePages(state, notifier),
            _chineseConvertMode(state, notifier),
          ]),
          if (!isWeb) ...[
            settingSectionTitle(
              context,
              serverBacked ? t.settings.clientNetwork : t.settings.network,
              icon: Icons.wifi_outlined,
            ),
            if (serverBacked)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CalmStatusBanner(
                  title: t.settings.clientNetworkSubtitle,
                  tone: CalmTone.info,
                ),
              ),
            settingCardGroup([
              proxyToggle(
                context,
                ref,
                enabled: state.proxySetting.enabled,
                type: state.proxySetting.type,
                currentProxy: state.proxySetting.address,
              ),
              settingCategoryTile(
                icon: Icons.dns_outlined,
                title: t.settings.doh,
                subtitle: state.dohSetting.enabled
                    ? t.settings.dohProviderCount(
                        count: state.dohSetting.providers.length,
                      )
                    : t.common.disabled,
                onTap: () => context.pushRoute(const DohSettingRoute()),
              ),
              settingSwitchTile(
                icon: Icons.lan_outlined,
                title: t.settings.blockPrivateNetwork,
                subtitle: t.settings.blockPrivateNetworkSubtitle,
                value: state.blockPrivateNetwork,
                onChanged: (value) {
                  notifier.updateState(
                    (current) => current.copyWith(blockPrivateNetwork: value),
                  );
                  // 立刻生效：配置变更会同步到已加载的插件。
                  applyPrivateNetworkPolicy(blockPrivateNetwork: value);
                },
              ),
            ]),
          ],
          if (isWeb || serverBacked) ...[
            settingSectionTitle(
              context,
              t.settings.serverNetwork,
              icon: Icons.cloud_outlined,
            ),
            if (isWeb)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CalmStatusBanner(
                  title: t.settings.serverNetworkWebHint,
                  tone: CalmTone.info,
                ),
              ),
            const ServerNetworkSection(),
          ],
          settingSectionTitle(
            context,
            t.settings.downloadBehavior,
            icon: Icons.download_outlined,
          ),
          settingCardGroup([
            settingSwitchTile(
              icon: Icons.download_outlined,
              title: t.settings.retryDownloadUntilSuccess,
              subtitle: t.settings.retryDownloadUntilSuccessSubtitle,
              value: state.retryDownloadUntilSuccess,
              onChanged: (value) {
                notifier.updateState(
                  (current) =>
                      current.copyWith(retryDownloadUntilSuccess: value),
                );
              },
            ),
            settingSwitchTile(
              icon: Icons.history_rounded,
              title: t.settings.keepDownloadHistory,
              subtitle: t.settings.keepDownloadHistorySubtitle,
              value: state.keepDownloadHistory,
              onChanged: (value) {
                notifier.updateState(
                  (current) => current.copyWith(keepDownloadHistory: value),
                );
                if (!value) {
                  unawaited(
                    DownloadQueueManager.instance.clearCompletedTasks(),
                  );
                }
              },
            ),
          ]),
          // _updateAccelerate(state, notifier),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _searchBookmarkProbePages(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    const options = [0, 1, 2, 3, 5];
    final current = options.contains(state.searchBookmarkProbePages)
        ? state.searchBookmarkProbePages
        : 3;
    return CalmListTile(
      leading: settingTileIcon(Icons.manage_search_outlined),
      title: t.searchBookmark.probePages,
      subtitle: t.searchBookmark.probePagesSubtitle,
      trailing: FluentDropdown<int>(
        value: current,
        displayValue: '$current',
        items: {for (final v in options) v: '$v'},
        onChanged: (int value) {
          notifier.updateState(
            (current) => current.copyWith(searchBookmarkProbePages: value),
          );
        },
      ),
    );
  }

  Widget _chineseConvertMode(
    GlobalSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final chineseConvertItems = <ChineseConvertMode, String>{
      ChineseConvertMode.off: t.settings.chineseConvertOff,
      ChineseConvertMode.simplified: t.settings.chineseConvertSimplified,
      ChineseConvertMode.traditional: t.settings.chineseConvertTraditional,
    };

    return CalmListTile(
      leading: settingTileIcon(Icons.translate_outlined),
      title: t.settings.chineseConvert,
      subtitle: t.settings.chineseConvertSubtitle,
      trailing: FluentDropdown<ChineseConvertMode>(
        value: state.chineseConvertMode,
        displayValue: chineseConvertItems[state.chineseConvertMode]!,
        items: chineseConvertItems,
        onChanged: (ChineseConvertMode value) {
          if (value == state.chineseConvertMode) return;
          notifier.updateState(
            (current) => current.copyWith(chineseConvertMode: value),
          );
        },
      ),
    );
  }
}
