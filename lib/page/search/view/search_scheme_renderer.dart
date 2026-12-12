import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart' hide SearchBar;
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/json/json_value.dart';
import 'package:zephyr/page/search/widget/history.dart';
import 'package:zephyr/page/search/widget/search_bar.dart';

import 'package:zephyr/page/search/view/search_scheme_json.dart';

import 'package:venire_design_system/venire_design_system.dart' show VenireDivider;

class SearchSchemeRenderer {
  SearchSchemeRenderer({required this.aggregateMode})
    : _schema = jsonDecode(searchPageSchemeJson) as Map<String, dynamic>;

  final Map<String, dynamic> _schema;
  final bool aggregateMode;

  Widget build() {
    final layout = asJsonMap(_schema['layout']);
    final children = asJsonList(layout['children']);
    final widgets = <Widget>[];

    for (final item in children) {
      final config = asJsonMap(item);
      final type = config['type']?.toString() ?? '';
      switch (type) {
        case 'searchBar':
          widgets.add(SearchBar(aggregateMode: aggregateMode));
          break;
        case 'divider':
          final height = (config['height'] as num?)?.toDouble() ?? 1;
          widgets.add(
            Builder(
              builder: (context) =>
                  VenireDivider(height: height, color: context.calm.border),
            ),
          );
          break;
        case 'history':
          final child = BlocSelector<SearchCubit, SearchStates, String>(
            selector: (state) => state.searchKeyword,
            builder: (context, keyword) =>
                HistoryWidget(aggregateMode: aggregateMode, keyword: keyword),
          );
          widgets.add(
            config['expanded'] == true ? Expanded(child: child) : child,
          );
          break;
        default:
          break;
      }
    }

    return Column(children: widgets);
  }
}
