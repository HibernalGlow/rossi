import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/plugin_store/cubit/plugin_store_cubit.dart';
import 'package:zephyr/plugin/source_visibility_policy.dart';
import 'package:zephyr/page/plugin_store/widgets/cloud_plugin_card.dart';
import 'package:zephyr/page/plugin_store/widgets/plugin_store_status_banner.dart';
import 'package:zephyr/plugin/utils/plugin_local_file_picker.dart';
import 'package:zephyr/util/system/external_link.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/search/search_history_field.dart';
import 'package:zephyr/widgets/search/search_history_store.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/page/plugin_store/models/cloud_plugin_item.dart';
import 'package:zephyr/widgets/popup_panel.dart';

import 'package:venire_design_system/venire_design_system.dart';

@RoutePage()
class PluginStorePage extends StatelessWidget {
  const PluginStorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PluginStoreCubit()..loadCloudPlugins(),
      child: const PluginStorePageContent(),
    );
  }
}

class PluginStorePageContent extends ConsumerStatefulWidget {
  const PluginStorePageContent({super.key});

  @override
  ConsumerState<PluginStorePageContent> createState() =>
      _PluginStorePageContentState();
}

class _PluginStorePageContentState
    extends ConsumerState<PluginStorePageContent> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showRestricted = ref.watch(
      globalSettingNotifierProvider.select(
        (setting) => setting.showRestrictedSources,
      ),
    );
    return BlocBuilder<PluginStoreCubit, PluginStoreState>(
      builder: (context, state) {
        return CalmPageScaffold(
          title: t.plugin.store,
          maxContentWidth: 840,
          bottomSafeArea: false,
          actions: [
            CalmIconButton(
              icon: Icons.refresh_rounded,
              tooltip: t.common.refresh,
              onPressed: state.cloudLoading
                  ? null
                  : context.read<PluginStoreCubit>().loadCloudPlugins,
            ),
          ],
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              CalmTextField(
                controller: _searchController,
                prefixIcon: Icons.search_rounded,
                hintText: t.plugin.searchHint,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              _buildInstallButtons(state.installing),
              const SizedBox(height: 18),
              _buildCloudPluginsSection(state, showRestricted: showRestricted),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchCard(ColorScheme colorScheme, bool installing) {
    return SearchHistoryField(
      history: SearchHistoryStore.local('plugin-store'),
      controller: _searchController,
      enabled: !installing,
      decoration: InputDecoration(
        hintText: t.plugin.searchHint,
        prefixIcon: const GlyphIcon(AppGlyphs.search),
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        isDense: true,
      ),
    );
  }

  Widget _buildInstallButtons(bool installing) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        CalmButton(
          label: t.plugin.localInstall,
          icon: Icons.folder_open_outlined,
          variant: CalmButtonVariant.tonal,
          size: CalmButtonSize.sm,
          onPressed: installing ? null : _installFromLocal,
        ),
        CalmButton(
          label: t.plugin.networkInstall,
          icon: Icons.language_rounded,
          variant: CalmButtonVariant.secondary,
          size: CalmButtonSize.sm,
          onPressed: installing ? null : _installFromNetwork,
        ),
      ],
    );
  }

  Widget _buildCloudPluginsSection(
    PluginStoreState state, {
    required bool showRestricted,
  }) {
    final cubit = context.read<PluginStoreCubit>();
    final m = context.calmMetrics;
    final query = _searchController.text.trim().toLowerCase();
    bool isRestricted(CloudPluginItem item) =>
        SourceVisibilityPolicy.isRestricted(
          uuid: item.manifest.uuid,
          name: item.manifest.name,
          describe: item.manifest.describe,
          repo: item.repo,
          declaredRestricted: item.manifest.declaredRestricted,
        );
    final hiddenRestrictedCount = showRestricted
        ? 0
        : state.cloudPlugins.where(isRestricted).length;
    final displayPlugins = state.cloudPlugins.where((item) {
      if (!showRestricted && isRestricted(item)) return false;
      if (query.isEmpty) return true;
      final name = item.manifest.name.toLowerCase();
      final creator = item.manifest.authorOf(item.repo).toLowerCase();
      final repo = item.repo.toLowerCase();
      return name.contains(query) ||
          creator.contains(query) ||
          repo.contains(query);
    }).toList();

    final hasData = state.cloudPlugins.isNotEmpty;
    final hasError = state.cloudError.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.installing) ...[
          PluginStoreStatusBanner(message: state.installMessage),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            const GlyphIcon(AppGlyphs.cloud, size: 18),
            const SizedBox(width: 8),
            Text(
              t.plugin.cloudPlugins,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            IconButton(
              tooltip: t.common.refresh,
              visualDensity: VisualDensity.compact,
              onPressed: state.cloudLoading
                  ? null
                  : context.read<PluginStoreCubit>().loadCloudPlugins,
              icon: state.cloudLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: M3ELoadingIndicator(size: 20),
                    )
                  : const GlyphIcon(AppGlyphs.refresh),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (state.cloudLoading && !hasData)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.cloudError,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: state.cloudLoading
                      ? null
                      : context.read<PluginStoreCubit>().loadCloudPlugins,
                  icon: const GlyphIcon(AppGlyphs.refresh),
                  label: Text(t.common.retry),
                ),
              ],
            ),
          )
        else if (!hasData)
          CalmEmptyState(
            icon: Icons.cloud_off_rounded,
            title: t.plugin.noCloudPlugins,
          )
        else if (displayPlugins.isEmpty)
          CalmEmptyState(
            icon: Icons.search_off_rounded,
            title: t.plugin.noMatchingPlugins,
          )
        else
          Column(
            children: displayPlugins
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CloudPluginCard(
                      item: item,
                      installing: state.installing,
                      onOpenHome: _openExternalUrl,
                      onInstall: () => context
                          .read<PluginStoreCubit>()
                          .installFromCloud(item),
                    ),
                  ),
                )
                .toList(),
          ),
        if (hiddenRestrictedCount > 0) ...[
          const SizedBox(height: 8),
          Text(
            t.plugin.restrictedSourcesHidden(count: hiddenRestrictedCount),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (state.cloudError.trim().isNotEmpty && hasData) ...[
          const SizedBox(height: 8),
          Text(
            state.cloudError,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final resolved = rawUrl.trim();
    if (resolved.isEmpty) {
      return;
    }
    final uri = Uri.tryParse(resolved);
    if (uri == null) {
      showErrorToast(t.plugin.invalidLink(url: resolved));
      return;
    }
    final opened = await openExternalUrl(uri);
    if (!opened) {
      showErrorToast(t.plugin.cannotOpenLink(url: resolved));
    }
  }

  Future<void> _installFromLocal() async {
    try {
      final file = await pickPluginScriptFile();
      if (file == null) {
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) {
        return;
      }
      await context.read<PluginStoreCubit>().installFromLocalBytes(
        bytes,
        fileName: file.name,
      );
    } catch (e) {
      logger.e(e);
      showErrorToast(t.plugin.readLocalPluginFailed(error: e.toString()));
    }
  }

  Future<void> _installFromNetwork() async {
    final url = await _showInputDialog(
      context,
      title: t.plugin.addFromNetwork,
      hintText: t.plugin.networkInstallHint,
    );
    if (url == null) {
      return;
    }

    final resolvedUrl = url.trim();
    if (resolvedUrl.isEmpty) {
      showErrorToast(t.plugin.urlCannotBeEmpty);
      return;
    }

    if (!mounted) {
      return;
    }
    await context.read<PluginStoreCubit>().installFromNetworkUrl(resolvedUrl);
  }

  Future<String?> _showInputDialog(
    BuildContext context, {
    required String title,
    required String hintText,
  }) {
    final controller = TextEditingController();
    return showPopupPanel<String>(
      presentation: PopupPresentation.relative,
      context: context,
      builder: (context) => PopupPanel(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hintText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.common.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(t.plugin.startInstall),
          ),
        ],
      ),
    );
  }
}
