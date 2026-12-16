import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';
import 'package:zephyr/plugin/local_comic_plugin.dart';

void onSearch(
  BuildContext context,
  WidgetRef ref,
  String keyword, {
  Map<String, dynamic>? pluginExtern,
  bool aggregateMode = true,
  Map<String, bool>? aggregateSources,
}) async {
  final searchCubit = context.read<SearchCubit>();
  final nextExtern = pluginExtern == null
      ? Map<String, dynamic>.from(searchCubit.state.pluginExtern)
      : Map<String, dynamic>.from(pluginExtern);
  final nextAggregateSources = aggregateSources == null
      ? Map<String, bool>.from(searchCubit.state.aggregateSources)
      : Map<String, bool>.from(aggregateSources);
  searchCubit.update(
    searchCubit.state.copyWith(
      searchKeyword: keyword,
      pluginExtern: nextExtern,
      aggregateSources: nextAggregateSources,
    ),
  );

  final event = SearchEvent().copyWith(searchStates: searchCubit.state);

  if (aggregateMode) {
    final registry = ref.read(pluginRegistryProvider);
    final availableSources = PluginRegistryService.I
        .sortPlugins(
          registry.plugins.values.where(
            (plugin) =>
                plugin.isEnabled &&
                !plugin.isDeleted &&
                !isLocalComicPluginId(plugin.uuid),
          ),
        )
        .map((plugin) => plugin.uuid)
        .toList();
    final selected = nextAggregateSources.isNotEmpty
        ? nextAggregateSources
        : {for (final source in availableSources) source: true};
    context.pushRoute(
      SearchAggregateResultRoute(
        searchEvent: event,
        searchCubit: searchCubit,
        selectedSources: selected,
      ),
    );
    return;
  }

  context.pushRoute(
    SearchResultRoute(searchEvent: event, searchCubit: searchCubit),
  );
}
