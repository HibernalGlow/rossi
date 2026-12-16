import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search/widget/search_input_dialog.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 本地列表使用与书架相同的原位搜索框，关闭时恢复原筛选与排序。
class SearchableListScaffold extends StatefulWidget {
  const SearchableListScaffold({
    super.key,
    required this.title,
    required this.builder,
    this.badge,
    this.maxContentWidth = 768,
    this.actions = const [],
  });
  final String title;
  final String? badge;
  final double maxContentWidth;
  final List<Widget> actions;
  final Widget Function(BuildContext, String query) builder;

  @override
  State<SearchableListScaffold> createState() => _SearchableListScaffoldState();
}

class _SearchableListScaffoldState extends State<SearchableListScaffold> {
  bool _searching = false;
  String _query = '';

  void _setQuery(String text) => setState(() => _query = text);

  void _closeSearch() => setState(() {
    _searching = false;
    _query = '';
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) {
          _closeSearch();
        }
      },
      child: CalmPageScaffold(
        title: widget.title,
        badge: widget.badge,
        maxContentWidth: widget.maxContentWidth,
        actions: [
          CalmIconButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            tooltip: _searching ? t.common.close : t.common.search,
            onPressed: () {
              if (_searching) {
                _closeSearch();
              } else {
                setState(() {
                  _searching = true;
                  _query = '';
                });
              }
            },
          ),
          ...widget.actions,
        ],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: SearchQueryField(
                  query: _query,
                  autoExpand: true,
                  editInPlace: true,
                  hintText: t.bookshelf.searchList,
                  semanticLabel: t.bookshelf.searchList,
                  closeOnSubmit: false,
                  onChanged: _setQuery,
                  onSubmitted: _setQuery,
                ),
              ),
            Expanded(
              child: widget.builder(context, _query.trim().toLowerCase()),
            ),
          ],
        ),
      ),
    );
  }
}
