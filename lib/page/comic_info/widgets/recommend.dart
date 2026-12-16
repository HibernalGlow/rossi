import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';

import 'package:zephyr/util/device/responsive.dart';

import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_mapper.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

class _DesktopDragScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
  };
}

class RecommendWidget extends StatelessWidget {
  final List<UnifiedComicListItem> comicList;

  const RecommendWidget({super.key, required this.comicList});

  bool get _isDesktop =>
      BreezePlatform.isWindows ||
      BreezePlatform.isMacOS ||
      BreezePlatform.isLinux;

  @override
  Widget build(BuildContext context) {
    if (comicList.isEmpty) {
      return const SizedBox.shrink();
    }
    final comicInfoList = mapToUnifiedComicSimplifyEntryInfoList(comicList);

    Widget scrollView = ComicFixedSizeHorizontalList(
      entries: comicInfoList,
      spacing: 10,
      roundedCorner: true,
      itemWidth: (isTabletWithOutContext() ? 200 : 150) * 0.75,
    );

    if (_isDesktop) {
      scrollView = ScrollConfiguration(
        behavior: _DesktopDragScrollBehavior(),
        child: scrollView,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: scrollView,
    );
  }
}
