import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show ConnectedButtonDisplayMode;

/// 阅读器工具栏自定义持久化键名（Rossi 与 Ptilo 嵌入式阅读器共用）。
const String kReaderToolbarCustomizationKey = 'reader.toolbarCustomization.v1';

/// 阅读器顶栏可自定义动作 ID。
abstract final class ReaderTopBarActionIds {
  static const String readingMode = 'readingMode';
  static const String upscale = 'upscale';
  static const String translate = 'translate';
  static const String zoom = 'zoom';
  static const String rotate = 'rotate';
  static const String layout = 'layout';
  static const String download = 'download';
  static const String fullscreen = 'fullscreen';
  static const String pinTopBar = 'pinTopBar';

  static const List<String> all = [
    readingMode,
    upscale,
    translate,
    zoom,
    rotate,
    layout,
    download,
    fullscreen,
    pinTopBar,
  ];

  static String labelOf(String id) => switch (id) {
    readingMode => '阅读模式与版式',
    upscale => 'AI 超分',
    translate => '当前页翻译',
    zoom => '画面缩放',
    rotate => '画面旋转',
    layout => '排布工具',
    download => '下载本漫',
    fullscreen => '全屏切换',
    pinTopBar => '固定顶栏',
    _ => id,
  };
}

/// 阅读器底栏可自定义动作 ID。
abstract final class ReaderBottomBarActionIds {
  static const String prevChapter = 'prevChapter';
  static const String chapterList = 'chapterList';
  static const String settings = 'settings';
  static const String nextChapter = 'nextChapter';
  static const String thumbnails = 'thumbnails';
  static const String pinBottomBar = 'pinBottomBar';
  static const String goHome = 'goHome';

  static const List<String> all = [
    prevChapter,
    chapterList,
    settings,
    nextChapter,
    thumbnails,
    pinBottomBar,
    goHome,
  ];

  static String labelOf(String id) => switch (id) {
    prevChapter => '上一章',
    chapterList => '章节目录',
    settings => '阅读设置',
    nextChapter => '下一章',
    thumbnails => '缩略图条',
    pinBottomBar => '固定底栏',
    goHome => '返回主页',
    _ => id,
  };
}

/// 工具栏按钮显示位置（对齐 Ptilo 顶部工具栏自定义规范）。
enum ReaderToolbarItemPlacement {
  /// 直接显示在工具栏主连接按钮组中。
  visible,

  /// 收入尾部「更多」菜单中。
  overflow,

  /// 完全隐藏。
  hidden;

  String get label => switch (this) {
    visible => '显示',
    overflow => '更多',
    hidden => '隐藏',
  };

  static ReaderToolbarItemPlacement fromWire(Object? raw) => switch (raw) {
    'visible' => visible,
    'overflow' => overflow,
    'hidden' => hidden,
    _ => visible,
  };
}

/// 单个阅读器工具栏按钮项的排序与显示规则。
@immutable
class ReaderToolbarItemRule {
  const ReaderToolbarItemRule({
    required this.id,
    required this.placement,
  });

  final String id;
  final ReaderToolbarItemPlacement placement;

  ReaderToolbarItemRule copyWith({
    String? id,
    ReaderToolbarItemPlacement? placement,
  }) => ReaderToolbarItemRule(
    id: id ?? this.id,
    placement: placement ?? this.placement,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'placement': placement.name,
  };

  factory ReaderToolbarItemRule.fromJson(Map<String, Object?> json) =>
      ReaderToolbarItemRule(
        id: (json['id'] as String?) ?? '',
        placement: ReaderToolbarItemPlacement.fromWire(json['placement']),
      );

  @override
  bool operator ==(Object other) =>
      other is ReaderToolbarItemRule &&
      other.id == id &&
      other.placement == placement;

  @override
  int get hashCode => Object.hash(id, placement);
}

/// 阅读器顶栏 + 底栏完整自定义配置。
@immutable
class ReaderToolbarCustomization {
  const ReaderToolbarCustomization({
    this.topBarItems = defaultTopBarItems,
    this.bottomBarItems = defaultBottomBarItems,
    this.buttonDisplayMode = ConnectedButtonDisplayMode.selectedLabel,
    this.showExternalSourceActions = true,
  });

  final List<ReaderToolbarItemRule> topBarItems;
  final List<ReaderToolbarItemRule> bottomBarItems;
  final ConnectedButtonDisplayMode buttonDisplayMode;
  final bool showExternalSourceActions;

  static const List<ReaderToolbarItemRule> defaultTopBarItems = [
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.readingMode,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.upscale,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.translate,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.zoom,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.rotate,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.layout,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.download,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.fullscreen,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderTopBarActionIds.pinTopBar,
      placement: ReaderToolbarItemPlacement.visible,
    ),
  ];

  static const List<ReaderToolbarItemRule> defaultBottomBarItems = [
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.prevChapter,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.chapterList,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.settings,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.nextChapter,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.pinBottomBar,
      placement: ReaderToolbarItemPlacement.visible,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.thumbnails,
      placement: ReaderToolbarItemPlacement.overflow,
    ),
    ReaderToolbarItemRule(
      id: ReaderBottomBarActionIds.goHome,
      placement: ReaderToolbarItemPlacement.overflow,
    ),
  ];

  static const ReaderToolbarCustomization defaults =
      ReaderToolbarCustomization();

  ReaderToolbarItemPlacement topPlacementOf(String id) {
    for (final rule in topBarItems) {
      if (rule.id == id) return rule.placement;
    }
    return ReaderToolbarItemPlacement.visible;
  }

  ReaderToolbarItemPlacement bottomPlacementOf(String id) {
    for (final rule in bottomBarItems) {
      if (rule.id == id) return rule.placement;
    }
    return ReaderToolbarItemPlacement.visible;
  }

  List<ReaderToolbarItemRule> get normalizedTopBarItems =>
      _normalize(topBarItems, defaultTopBarItems);

  List<ReaderToolbarItemRule> get normalizedBottomBarItems =>
      _normalize(bottomBarItems, defaultBottomBarItems);

  static List<ReaderToolbarItemRule> _normalize(
    List<ReaderToolbarItemRule> configured,
    List<ReaderToolbarItemRule> defaults,
  ) {
    final valid = {for (final d in defaults) d.id};
    final out = <ReaderToolbarItemRule>[];
    final seen = <String>{};
    for (final r in configured) {
      if (valid.contains(r.id) && seen.add(r.id)) {
        out.add(r);
      }
    }
    for (final d in defaults) {
      if (seen.add(d.id)) {
        out.add(d);
      }
    }
    return out;
  }

  ReaderToolbarCustomization copyWith({
    List<ReaderToolbarItemRule>? topBarItems,
    List<ReaderToolbarItemRule>? bottomBarItems,
    ConnectedButtonDisplayMode? buttonDisplayMode,
    bool? showExternalSourceActions,
  }) => ReaderToolbarCustomization(
    topBarItems: topBarItems ?? this.topBarItems,
    bottomBarItems: bottomBarItems ?? this.bottomBarItems,
    buttonDisplayMode: buttonDisplayMode ?? this.buttonDisplayMode,
    showExternalSourceActions:
        showExternalSourceActions ?? this.showExternalSourceActions,
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    'topBarItems': [for (final r in topBarItems) r.toJson()],
    'bottomBarItems': [for (final r in bottomBarItems) r.toJson()],
    'buttonDisplayMode': buttonDisplayMode.name,
    'showExternalSourceActions': showExternalSourceActions,
  };

  factory ReaderToolbarCustomization.fromJson(Map<String, Object?> json) {
    List<ReaderToolbarItemRule> parseList(
      Object? raw,
      List<ReaderToolbarItemRule> fallback,
    ) {
      if (raw is! List) return fallback;
      final out = <ReaderToolbarItemRule>[];
      final seen = <String>{};
      for (final item in raw.whereType<Map>()) {
        final rule = ReaderToolbarItemRule.fromJson(
          item.cast<String, Object?>(),
        );
        if (rule.id.isNotEmpty && seen.add(rule.id)) {
          out.add(rule);
        }
      }
      return out.isEmpty ? fallback : out;
    }

    return ReaderToolbarCustomization(
      topBarItems: parseList(json['topBarItems'], defaultTopBarItems),
      bottomBarItems: parseList(json['bottomBarItems'], defaultBottomBarItems),
      buttonDisplayMode: ConnectedButtonDisplayMode.fromWire(
        json['buttonDisplayMode'],
        fallback: ConnectedButtonDisplayMode.selectedLabel,
      ),
      showExternalSourceActions:
          json['showExternalSourceActions'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderToolbarCustomization &&
      listEquals(other.topBarItems, topBarItems) &&
      listEquals(other.bottomBarItems, bottomBarItems) &&
      other.buttonDisplayMode == buttonDisplayMode &&
      other.showExternalSourceActions == showExternalSourceActions;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(topBarItems),
    Object.hashAll(bottomBarItems),
    buttonDisplayMode,
    showExternalSourceActions,
  );
}

/// 全局共享的阅读器工具栏自定义状态源（自动持久化到 SharedPreferences）。
class ReaderToolbarCustomizationStore extends ChangeNotifier {
  ReaderToolbarCustomizationStore._();

  static final ReaderToolbarCustomizationStore instance =
      ReaderToolbarCustomizationStore._();

  ReaderToolbarCustomization _value = ReaderToolbarCustomization.defaults;
  bool _loaded = false;
  bool _loading = false;

  ReaderToolbarCustomization get value {
    if (!_loaded && !_loading) {
      _load();
    }
    return _value;
  }

  Future<void> _load() async {
    _loading = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kReaderToolbarCustomizationKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _value = ReaderToolbarCustomization.fromJson(
            decoded.cast<String, Object?>(),
          );
          notifyListeners();
        }
      }
    } catch (_) {
      // 测试环境或首次启动无存储时保持默认。
    } finally {
      _loaded = true;
      _loading = false;
    }
  }

  Future<void> update(
    ReaderToolbarCustomization Function(ReaderToolbarCustomization current) fn,
  ) async {
    final next = fn(_value);
    if (next == _value) return;
    _value = next;
    _loaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kReaderToolbarCustomizationKey,
        jsonEncode(next.toJson()),
      );
    } catch (_) {}
  }

  Future<void> reset() => update((_) => ReaderToolbarCustomization.defaults);
}
