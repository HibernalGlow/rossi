import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/network/http/plugin/unified_comic_plugin.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search/widget/search_bar.dart'
    show showPluginAdvancedSearchDialog;
import 'package:zephyr/page/search/widget/search_input_dialog.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/discover/service/discover_tab_scope.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/search/model/plugin_search_history_store.dart';

import 'package:venire_design_system/venire_design_system.dart';

class SearchResultBar extends StatelessWidget implements PreferredSizeWidget {
  const SearchResultBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.calm;

    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: c.bg,
      foregroundColor: c.text,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0, // 清除默认边距，完全自定义
      automaticallyImplyLeading: false, // 禁用默认返回键，我们自己画
      // 2. 核心内容区域
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 左侧返回按钮
            IconButton(
              icon: const GlyphIcon(AppGlyphs.arrowBack),
              onPressed: () =>
                  popTabOrClose(context, otherwise: () => context.maybePop()),
            ),
            if (context.calmMetrics.isPhone) const SizedBox(width: 6),

            // 点击关键词回到搜索页。
            Expanded(
              child: BlocBuilder<SearchCubit, SearchStates>(
                builder: (context, state) => SearchQueryField(
                  query: state.searchKeyword,
                  history: PluginSearchHistoryStore(
                    context.read<GlobalSettingCubit>(),
                    state.from,
                  ),
                  hintText: t.search.searchHint,
                  semanticLabel: t.search.title,
                  onTap: () => _openSearchPage(context),
                ),
              ),
            ),

            if (context.calmMetrics.isPhone) const SizedBox(width: 6),
            // 右侧高级搜索按钮
            IconButton(
              icon: const GlyphIcon(AppGlyphs.sliders),
              onPressed: () {
                _search(context);
              },
            ),
          ],
        ),
      ),

      // 3. 底部分割线
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: VenireDivider(height: 1, thickness: 1, color: c.border),
      ),
    );
  }

  void _openSearchPage(BuildContext context) {
    // 在发现页的标签里：根栈上只有导航栏，「弹回去」与「换一页」两件事都不成立，
    // 所以开一条搜索标签。
    final tabs = DiscoverTabScope.maybeOf(context);
    if (tabs != null) {
      tabs.openSearchInput(
        context.read<SearchCubit>().state,
        aggregateMode: false,
      );
      return;
    }

    final stack = context.router.stack;
    if (stack.length <= 1) {
      return;
    }

    final previousRoute = stack[stack.length - 2];
    if (previousRoute.name == SearchRoute.name) {
      context.maybePop();
      return;
    }

    context.replaceRoute(
      SearchRoute(
        key: ValueKey(const Uuid().v4()),
        searchState: context.read<SearchCubit>().state,
        aggregateMode: false,
      ),
    );
  }

  Future<void> _search(BuildContext context) async {
    final searchCubit = context.read<SearchCubit>();
    // 弹窗以「干净输入」为基：结果页成功一次后 pluginExtern 已经是分页游标
    // （nextUrl / prevUrl），直接展开会把游标当成用户筛选参数写回输入。
    final inputStates = withSearchInputExtern(searchCubit.state);
    final source = inputStates.from;
    if (source.trim().isEmpty) {
      showWarningToast(t.search.advancedSearchNotSupported);
      return;
    }
    final scheme = await _loadAdvancedSearchScheme(
      source,
      searchInputExtern(inputStates),
    );
    if (!context.mounted) {
      return;
    }
    if (scheme == null) {
      showWarningToast(t.search.advancedSearchNotSupported);
      return;
    }
    final states = await showPluginAdvancedSearchDialog(
      context,
      initialState: inputStates,
      fields: scheme.fields,
      values: scheme.values,
    );

    if (states == null) return;
    // 弹窗回写的 extern 只含干净输入 + 本次选择的筛选/排序参数，同步记成新的
    // 输入基线，后续再展开或订阅都不会带回分页游标。
    final next = states.copyWith(
      inputPluginExtern: Map<String, dynamic>.from(states.pluginExtern),
    );
    searchCubit.update(next);
    if (!context.mounted) return;

    final searchBloc = context.read<SearchBloc>();
    searchBloc.add(SearchEvent().copyWith(searchStates: next));
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1); // 高度要加上分割线

  Future<_AdvancedSearchScheme?> _loadAdvancedSearchScheme(
    String from,
    Map<String, dynamic> extern,
  ) async {
    try {
      final response = await callUnifiedComicPlugin(
        from: from,
        fnPath: 'getAdvancedSearchScheme',
        core: const <String, dynamic>{},
        extern: extern,
      );
      final scheme = Map<String, dynamic>.from(
        (response.data['scheme'] as Map?) ?? const <String, dynamic>{},
      );
      final data = Map<String, dynamic>.from(
        (response.data['data'] as Map?) ?? const <String, dynamic>{},
      );
      final fields = ((scheme['fields'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (fields.isEmpty) {
        return null;
      }

      final values = Map<String, dynamic>.from(
        (data['values'] as Map?) ?? const <String, dynamic>{},
      );
      _mergeExternValues(fields, extern, values);
      return _AdvancedSearchScheme(
        source: response.source.isNotEmpty ? response.source : from,
        fields: fields,
        values: values,
      );
    } catch (_) {
      return null;
    }
  }

  void _mergeExternValues(
    List<Map<String, dynamic>> fields,
    Map<String, dynamic> extern,
    Map<String, dynamic> values,
  ) {
    for (final field in fields) {
      final key = field['key']?.toString() ?? '';
      if (key.isEmpty || !extern.containsKey(key)) {
        continue;
      }
      final externValue = extern[key];
      if (externValue is Map) {
        values[key] = externValue.entries
            .where((entry) => entry.value == true)
            .map((entry) => entry.key.toString())
            .toList();
      } else {
        values[key] = externValue;
      }
    }
  }
}

class _AdvancedSearchScheme {
  const _AdvancedSearchScheme({
    required this.source,
    required this.fields,
    required this.values,
  });

  final String source;
  final List<Map<String, dynamic>> fields;
  final Map<String, dynamic> values;
}

/// 高级搜索对话框的返回：应用筛选。
class _AdvancedSearchDialogResult {
  const _AdvancedSearchDialogResult({required this.states});

  final SearchStates states;
}

class _PluginAdvancedSearchDialog extends StatefulWidget {
  const _PluginAdvancedSearchDialog({
    required this.initialState,
    required this.scheme,
  });

  final SearchStates initialState;
  final _AdvancedSearchScheme scheme;

  @override
  State<_PluginAdvancedSearchDialog> createState() =>
      _PluginAdvancedSearchDialogState();
}

class _PluginAdvancedSearchDialogState
    extends State<_PluginAdvancedSearchDialog> {
  late final Map<String, dynamic> _values;

  @override
  void initState() {
    super.initState();
    _values = Map<String, dynamic>.from(widget.scheme.values);
  }

  @override
  Widget build(BuildContext context) {
    return PopupPanel(
      title: Text(t.search.advancedSearchOptions),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...widget.scheme.fields.map((field) => _buildField(context, field)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.common.cancel),
        ),
        FilledButton(
          onPressed: () {
            final nextExtern = <String, dynamic>{
              ...widget.initialState.pluginExtern,
            };
            for (final field in widget.scheme.fields) {
              final key = field['key']?.toString() ?? '';
              final kind = field['kind']?.toString() ?? '';
              if (key.isEmpty) continue;
              if (kind == 'choice') {
                nextExtern[key] = _values[key];
              } else if (kind == 'multiChoice') {
                nextExtern[key] = _multiValues(key);
              } else if (kind == 'switch') {
                nextExtern[key] = _switchValue(key);
              } else if (kind == 'text') {
                nextExtern[key] = _textValue(key);
              }
            }
            Navigator.of(context).pop(
              _AdvancedSearchDialogResult(
                states: widget.initialState.copyWith(pluginExtern: nextExtern),
              ),
            );
          },
          child: Text(t.common.apply),
        ),
      ],
    );
  }

  Widget _buildField(BuildContext context, Map<String, dynamic> field) {
    final key = field['key']?.toString() ?? '';
    final label = field['label']?.toString() ?? key;
    final kind = field['kind']?.toString() ?? 'choice';
    if (key.isEmpty) {
      return const SizedBox.shrink();
    }

    if (kind == 'switch') {
      final current = _switchValue(key);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SettingGroup.switchTile(
          value: current,
          title: Text(label),
          contentPadding: EdgeInsets.zero,
          onChanged: (value) {
            setState(() {
              _values[key] = value;
            });
          },
        ),
      );
    }

    if (kind == 'text') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          initialValue: _textValue(key),
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
          ),
          onChanged: (value) {
            _values[key] = value;
          },
        ),
      );
    }

    final options = ((field['options'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (options.isEmpty) {
      return const SizedBox.shrink();
    }
    if (kind == 'multiChoice') {
      final selected = _multiValues(key);
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    selected.isEmpty
                        ? t.search.notSelected
                        : t.search.selectedCount(count: selected.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () async {
                    final values = await showVenireMultiChoiceDialog(
                      context,
                      title: label,
                      options: options
                          .map(
                            (option) => VenireMultiChoiceOption(
                              label:
                                  option['label']?.toString() ??
                                  option['value']?.toString() ??
                                  '',
                              value: option['value']?.toString() ?? '',
                            ),
                          )
                          .toList(),
                      initialSelected: selected,
                      confirmText: t.common.apply,
                      useFilledConfirmButton: true,
                      width: 420,
                      height: 420,
                    );
                    if (values == null) {
                      return;
                    }
                    setState(() {
                      _values[key] = values.toList();
                    });
                  },
                  child: Text(t.common.select),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (kind != 'choice') {
      return const SizedBox.shrink();
    }

    final current = _values[key]?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((option) {
              final value = option['value']?.toString() ?? '';
              final text = option['label']?.toString() ?? value;
              return ChoiceChip(
                showCheckmark: false,
                label: Text(text),
                selected: current == value,
                onSelected: (selected) {
                  if (!selected) {
                    return;
                  }
                  setState(() {
                    _values[key] = option['value'];
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  List<String> _multiValues(String key) {
    final value = _values[key];
    if (value is List) {
      return value.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    if (value is Map) {
      return value.entries
          .where((entry) => entry.value == true)
          .map((entry) => entry.key.toString())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const <String>[];
  }

  bool _switchValue(String key) {
    final value = _values[key];
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    final text = value?.toString().toLowerCase();
    return text == 'true' || text == '1';
  }

  String _textValue(String key) {
    final value = _values[key];
    return value == null ? '' : value.toString();
  }
}
