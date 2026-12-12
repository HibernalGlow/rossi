import 'package:flutter/widgets.dart';

class RossiReaderVideoNavigation extends InheritedWidget {
  const RossiReaderVideoNavigation({
    super.key,
    required this.toggleFullscreen,
    required this.openLocalPage,
    required super.child,
  });

  final VoidCallback? toggleFullscreen;
  final ValueChanged<int> openLocalPage;

  static RossiReaderVideoNavigation? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RossiReaderVideoNavigation>();

  @override
  bool updateShouldNotify(RossiReaderVideoNavigation oldWidget) =>
      toggleFullscreen != oldWidget.toggleFullscreen ||
      openLocalPage != oldWidget.openLocalPage;
}
