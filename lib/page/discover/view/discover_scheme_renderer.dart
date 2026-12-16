import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/device/responsive.dart';
import 'package:zephyr/util/json/json_value.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_mapper.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/section_header.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/type/enum.dart';

class DiscoverSchemeRenderer {
  const DiscoverSchemeRenderer();

  String title(Map<String, dynamic> scheme, String fallback) {
    return scheme['title']?.toString() ?? fallback;
  }

  Widget buildPage(
    BuildContext context, {
    required String from,
    required Map<String, dynamic> scheme,
    required Map<String, dynamic> data,
    required Future<void> Function() onReachBottom,
    required Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
    required bool isLoadingMore,
    required bool showLoadMoreRetry,
    required VoidCallback onRetryLoadMore,
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    double bottomPadding = 0,
  }) {
    final body = asJsonMap(scheme['body']);
    final content = _buildNode(
      context,
      node: body,
      data: data,
      from: from,
      onAction: onAction,
    );

    final children = <Widget>[content];
    if (isLoadingMore) {
      children.add(
        const CalmBottomLoader(status: CalmBottomLoaderStatus.loading),
      );
    } else if (showLoadMoreRetry) {
      children.add(
        CalmBottomLoader(
          status: CalmBottomLoaderStatus.error,
          errorText: t.searchResult.retry,
          onRetry: onRetryLoadMore,
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.maxScrollExtent <= 0) {
          return false;
        }
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent * 0.9) {
          onReachBottom();
        }
        return false;
      },
      child: ComicCoverSurface(
        child: ListView(
          physics: physics ?? const AlwaysScrollableScrollPhysics(),
          shrinkWrap: shrinkWrap,
          padding: bottomPadding > 0
              ? EdgeInsets.only(bottom: bottomPadding)
              : null,
          children: children,
        ).withWindowsWheel(),
      ),
    );
  }

  Widget _buildNode(
    BuildContext context, {
    required Map<String, dynamic> node,
    required Map<String, dynamic> data,
    required String from,
    required Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
  }) {
    final type = node['type']?.toString() ?? '';
    switch (type) {
      case 'list':
        final children = asJsonList(node['children'])
            .map(
              (item) => _buildNode(
                context,
                node: asJsonMap(item),
                data: data,
                from: from,
                onAction: onAction,
              ),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      case 'chip-list':
        return _buildChipList(context, _resolveItems(node, data), onAction);
      case 'action-grid':
        return _buildActionGrid(
          context,
          _resolveItems(node, data),
          from,
          onAction,
        );
      case 'comic-section-list':
        return _buildComicSectionList(
          context,
          _resolveItems(node, data),
          from,
          onAction,
        );
      case 'comic-grid':
        return _buildComicGrid(
          _resolveItems(node, data),
          from: from,
          title: node['title']?.toString() ?? '',
          action: asJsonMap(node['action']),
          onAction: onAction,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildChipList(
    BuildContext context,
    List<Map<String, dynamic>> items,
    Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
  ) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: items.map((item) {
          final label = item['label']?.toString() ?? '';
          return CalmInputChip(
            label: label.let(convertChineseForDisplay),
            onTap: () => onAction(asJsonMap(item['action'])),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildActionGrid(
    BuildContext context,
    List<Map<String, dynamic>> items,
    String from,
    Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
  ) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final m = context.calmMetrics;
    const spacing = 12.0;

    return GridView.builder(
      padding: const EdgeInsets.all(spacing),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        // 移动端字阶变大，格子留更多纵向空间，避免两行标题被裁切。
        childAspectRatio: m.isMobile ? 0.68 : 0.8,
      ),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final title = item['title']?.toString() ?? '';
        final cover = asJsonMap(item['cover']);
        final coverUrl = cover['url']?.toString().trim() ?? '';
        final coverPath = cover['path']?.toString().trim() ?? '';

        return Builder(
          builder: (cardContext) => GestureDetector(
            onTap: () => onAction(asJsonMap(item['action']), cardContext),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LayoutBuilder(
                      builder: (context, constraints) => CoverWidget(
                        title: title,
                        fileServer: coverUrl,
                        path: coverPath,
                        id: title,
                        pictureType: PictureType.category,
                        cornerRadius: 12,
                        from: from,
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Flexible(
                  child: Text(
                    title.let(convertChineseForDisplay),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: m.bodyLarge,
                      fontWeight: FontWeight.w500,
                      color: context.calm.text2,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildComicSectionList(
    BuildContext context,
    List<Map<String, dynamic>> sections,
    String from,
    Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
  ) {
    if (sections.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: sections.map((section) {
        final title = section['title']?.toString() ?? '';
        final subtitle = section['subtitle']?.toString() ?? '';
        final items = asJsonList(section['items'])
            .map((item) => asJsonMap(item))
            .toList();
        final entries = mapToUnifiedComicSimplifyEntryInfoList(
          items,
          source: from,
        );

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: title.let(convertChineseForDisplay),
                subtitle: subtitle.let(convertChineseForDisplay),
                onTap: _isActionable(section['action'])
                    ? () => onAction(asJsonMap(section['action']))
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: ComicFixedSizeHorizontalList(
                  entries: entries,
                  spacing: 10,
                  itemWidth: (isTabletWithOutContext() ? 200 : 150) * 0.75,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildComicGrid(
    List<Map<String, dynamic>> items, {
    required String from,
    required String title,
    required Map<String, dynamic> action,
    required Future<void> Function(
      Map<String, dynamic> action, [
      BuildContext? coverContext,
    ])
    onAction,
  }) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final entries = mapToUnifiedComicSimplifyEntryInfoList(items, source: from);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.trim().isNotEmpty)
          SectionHeader(
            title: title.let(convertChineseForDisplay),
            onTap: _isActionable(action) ? () => onAction(action) : null,
          ),
        ComicSimplifyEntryGridView(
          entries: entries,
          type: ComicEntryType.normal,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(10),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> _resolveItems(
    Map<String, dynamic> node,
    Map<String, dynamic> data,
  ) {
    final key = node['key']?.toString() ?? '';
    if (key.isEmpty) {
      return const <Map<String, dynamic>>[];
    }
    return asJsonList(data[key]).map((item) => asJsonMap(item)).toList();
  }

  bool _isActionable(dynamic value) {
    final action = asJsonMap(value);
    final type = action['type']?.toString().trim() ?? '';
    return type.isNotEmpty && type != 'none';
  }
}
