import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/rossi_flutter_material_bridge.dart';
import 'package:zephyr/page/setting/common/setting_entry_list.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';

typedef RossiStagePanel = ({
  String id,
  IconData icon,
  String title,
  String value,
  Widget child,
});

/// Rossi 版最新控制舞台（与 Ptilo `PtiloSettingsControlStage` 保持 1:1 交互与连线/画布风格）：
/// - 基于 `venire_settings_kit` 的 `VenireSettingsLivePreview`；
/// - 支持引线模式（桌面 2D Bento 连线 + 窄屏边缘轨道引线）、自由节点画布（含图层拆解）与列表模式；
/// - 点击任意节点卡片，在舞台下方以阅读宽（840dp）原地展开真实设置表单，保持单所有权不重复造表单。
class RossiSettingsControlStage extends StatefulWidget {
  const RossiSettingsControlStage({
    super.key,
    required this.name,
    required this.panels,
    this.preview,
    this.trailingWidgets = const <Widget>[],
  });

  final String name;
  final List<RossiStagePanel> panels;
  final Widget? preview;
  final List<Widget> trailingWidgets;

  @override
  State<RossiSettingsControlStage> createState() =>
      _RossiSettingsControlStageState();
}

class _RossiSettingsControlStageState extends State<RossiSettingsControlStage> {
  String? _active;
  final _detailKey = GlobalKey();
  final _boardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    venireSettingSectionJumpRequest.addListener(_onJumpRequest);
  }

  @override
  void didUpdateWidget(covariant RossiSettingsControlStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _active = null;
    }
  }

  @override
  void dispose() {
    venireSettingSectionJumpRequest.removeListener(_onJumpRequest);
    super.dispose();
  }

  void _onJumpRequest() {
    final request = venireSettingSectionJumpRequest.value;
    if (request?.pageId == widget.name &&
        widget.panels.any((panel) => panel.id == request!.sectionId)) {
      _open(request!.sectionId);
    }
  }

  void _open(String? id) {
    setState(() => _active = id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = (id == null ? _boardKey : _detailKey).currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.06,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  VenireLivePreviewStrings _localizedStrings(BuildContext context) {
    final isEn = LocaleSettings.currentLocale.languageCode == 'en';
    if (isEn) {
      return const VenireLivePreviewStrings(
        show: 'Enabled',
        hidden: 'Hidden',
        close: 'Close',
        modeCallout: 'Callout',
        modeCanvas: 'Canvas',
        modeList: 'List',
        layerBreakdown: 'Layers',
        resetView: 'Reset View',
        shuffleShapes: 'Shuffle Shapes',
        editLayout: 'Edit Layout',
        doneLayout: 'Done',
        resetLayout: 'Reset Defaults',
        stageWidgetTitle: 'Live Preview',
      );
    }
    return const VenireLivePreviewStrings(
      show: '已启用',
      hidden: '未启用',
      close: '关闭',
      modeCallout: '引线',
      modeCanvas: '画布',
      modeList: '列表',
      layerBreakdown: '图层拆解',
      resetView: '重置视角',
      shuffleShapes: '换一组形状',
      editLayout: '编辑布局',
      doneLayout: '完成布局',
      resetLayout: '恢复默认',
      stageWidgetTitle: '实时预览',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final panels = widget.panels;
    final selected = panels.where((p) => p.id == _active).firstOrNull;
    final strings = _localizedStrings(context);

    return RossiFlutterMaterialBridge(
      child: Column(
        key: _boardKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
        VenireSettingsLivePreview(
          key: ValueKey('rossi_${widget.name}_live_preview'),
          overflow: VenireLivePreviewOverflow.callout,
          calloutCardWidth: 284,
          minStageWidth: 320,
          strings: strings,
          items: [
            for (final panel in panels)
              VenireLivePreviewItem(
                id: panel.id,
                label: panel.title,
                visible: true,
                selfFramed: true,
                onOpenEditor: () => _open(panel.id),
                editorBuilder: (_) => VenireSettingsActionNode(
                  key: ValueKey('rossi_stage_node_${panel.id}'),
                  title: panel.title,
                  icon: panel.icon,
                  value: panel.value,
                  selected: _active == panel.id,
                  onOpen: () => _open(_active == panel.id ? null : panel.id),
                ),
              ),
          ],
          stageBuilder: (context) =>
              widget.preview ??
              VenireSettingsFlow(
                steps: [
                  for (final p in panels)
                    (
                      id: p.id,
                      icon: p.icon,
                      label: p.value.isEmpty ? p.title : p.value,
                    ),
                ],
              ),
        ),
        if (selected != null)
          Center(
            child: ConstrainedBox(
              key: _detailKey,
              constraints: const BoxConstraints(maxWidth: 840),
              child: M3ECard(
                variant: M3ECardVariant.filled,
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(28),
                elevation: 0,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  key: ValueKey('rossi_stage_detail_${selected.id}'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(selected.icon, color: scheme.primary),
                      title: Text(
                        selected.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      trailing: IconButton.filledTonal(
                        tooltip: strings.close,
                        onPressed: () => _open(null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                    const SizedBox(height: 4),
                    selected.child,
                  ],
                ),
              ),
            ),
          ),
        if (widget.trailingWidgets.isNotEmpty)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.trailingWidgets,
              ),
            ),
          ),
      ],
      ),
    );
  }
}

/// 从 Rossi 现有设置页的 `ListView` / `SettingEntryList` 中无损提取分组面板，
/// 自动升级为 `RossiSettingsControlStage`，同时确保任何独立自定义组件都不丢失。
class RossiSettingsAutoStageExtractor {
  static ({List<RossiStagePanel> panels, List<Widget> trailing})? extract(
    String pageId,
    Widget child,
  ) {
    final rawChildren = _extractChildren(child);
    if (rawChildren == null || rawChildren.isEmpty) return null;

    final panels = <RossiStagePanel>[];
    final trailing = <Widget>[];
    final looseExtras = <Widget>[];
    var unnamedIndex = 0;

    for (final item in rawChildren) {
      if (_isPureSpacer(item)) continue;

      if (item is SettingGroup) {
        final idx = panels.length;
        final title = (item.title != null && item.title!.trim().isNotEmpty)
            ? item.title!.trim()
            : '分组 ${++unnamedIndex}';
        final id = item.sectionId ?? '$pageId.group_$idx';
        panels.add((
          id: id,
          icon: _iconForGlyph(item.icon, fallbackIndex: idx),
          title: title,
          value: '${item.children.length} 项配置',
          child: item,
        ));
      } else if (item is SettingSectionCard) {
        final idx = panels.length;
        final title = (item.title != null && item.title!.trim().isNotEmpty)
            ? item.title!.trim()
            : '分组 ${++unnamedIndex}';
        final id = item.sectionId ?? '$pageId.card_$idx';
        panels.add((
          id: id,
          icon: _iconForObject(item.icon, fallbackIndex: idx),
          title: title,
          value: '${item.children.length} 项配置',
          child: item,
        ));
      } else if (item is FilledButton || item is OutlinedButton) {
        trailing.add(
          Padding(padding: const EdgeInsets.only(top: 8), child: item),
        );
      } else {
        looseExtras.add(item);
      }
    }

    if (panels.length < 2) return null;

    if (looseExtras.isNotEmpty) {
      trailing.insert(
        0,
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: looseExtras,
          ),
        ),
      );
    }

    return (panels: panels, trailing: trailing);
  }

  static List<Widget>? _extractChildren(Widget widget) {
    if (widget is ListView) {
      final delegate = widget.childrenDelegate;
      if (delegate is SliverChildListDelegate) {
        return delegate.children;
      }
    }
    if (widget is SettingEntryList) {
      return widget.children;
    }
    return null;
  }

  static bool _isPureSpacer(Widget widget) =>
      widget is SizedBox && widget.child == null;

  static IconData _iconForObject(Object? icon, {required int fallbackIndex}) {
    if (icon is IconData) return icon;
    if (icon is Glyph) {
      return _iconForGlyph(icon, fallbackIndex: fallbackIndex);
    }
    return _fallbackIcon(fallbackIndex);
  }

  static IconData iconForGlyph(Glyph? glyph, {int fallbackIndex = 0}) =>
      _iconForGlyph(glyph, fallbackIndex: fallbackIndex);

  static IconData _iconForGlyph(Glyph? glyph, {required int fallbackIndex}) {
    if (glyph == null) return _fallbackIcon(fallbackIndex);
    if (glyph == AppGlyphs.palette) return Icons.palette_rounded;
    if (glyph == AppGlyphs.motion) return Icons.animation_rounded;
    if (glyph == AppGlyphs.translate) return Icons.translate_rounded;
    if (glyph == AppGlyphs.devices) return Icons.devices_rounded;
    if (glyph == AppGlyphs.layoutTabs) return Icons.view_sidebar_rounded;
    if (glyph == AppGlyphs.compass) return Icons.explore_rounded;
    if (glyph == AppGlyphs.columnsThree) return Icons.view_column_rounded;
    if (glyph == AppGlyphs.bell) return Icons.notifications_rounded;
    if (glyph == AppGlyphs.sliders) return Icons.tune_rounded;
    if (glyph == AppGlyphs.book) return Icons.menu_book_rounded;
    if (glyph == AppGlyphs.wand) return Icons.auto_fix_high_rounded;
    if (glyph == AppGlyphs.folder) return Icons.folder_rounded;
    if (glyph == AppGlyphs.bookmark) return Icons.bookmarks_rounded;
    if (glyph == AppGlyphs.storage) return Icons.storage_rounded;
    if (glyph == AppGlyphs.shield) return Icons.verified_user_rounded;
    if (glyph == AppGlyphs.sync) return Icons.sync_rounded;
    if (glyph == AppGlyphs.archive) return Icons.backup_rounded;
    if (glyph == AppGlyphs.dashboard) return Icons.dashboard_rounded;
    if (glyph == AppGlyphs.gamepad) return Icons.sports_esports_rounded;
    if (glyph == AppGlyphs.wifi) return Icons.public_rounded;
    if (glyph == AppGlyphs.settings) return Icons.settings_rounded;
    if (glyph == AppGlyphs.speed) return Icons.speed_rounded;
    if (glyph == AppGlyphs.bug) return Icons.bug_report_rounded;
    if (glyph == AppGlyphs.info) return Icons.info_rounded;
    if (glyph == AppGlyphs.place) return Icons.place_rounded;
    if (glyph == AppGlyphs.hourglass) return Icons.hourglass_bottom_rounded;
    if (glyph == AppGlyphs.sparkle) return Icons.auto_awesome_rounded;
    return _fallbackIcon(fallbackIndex);
  }

  static IconData _fallbackIcon(int index) {
    const icons = <IconData>[
      Icons.tune_rounded,
      Icons.layers_rounded,
      Icons.auto_awesome_rounded,
      Icons.widgets_rounded,
      Icons.palette_rounded,
      Icons.settings_rounded,
    ];
    return icons[index % icons.length];
  }
}

/// 为核心视觉设置页提供真实交互式 Live Preview（含 `VenirePreviewTarget` 锚点，
/// 使连线与画布节点直接连到真实 UI 预览部件上）。
Widget? buildRossiLivePreviewForPage(
  BuildContext context, {
  required String pageId,
  required List<RossiStagePanel> panels,
}) {
  switch (pageId) {
    case 'appearance':
      return _RossiAppearanceLivePreview(panels: panels);
    case 'toast':
      return _RossiToastLivePreview(panels: panels);
    default:
      return null;
  }
}

class _RossiAppearanceLivePreview extends StatelessWidget {
  const _RossiAppearanceLivePreview({required this.panels});

  final List<RossiStagePanel> panels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.watch<GlobalSettingCubit?>()?.state;
    final themeId = panels.isNotEmpty ? panels[0].id : 'appearance.group_0';
    final motionId = panels.length > 1 ? panels[1].id : themeId;
    final langId = panels.length > 2 ? panels[2].id : themeId;
    final chromeId = panels.length > 3 ? panels[3].id : themeId;

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          VenirePreviewTarget(
            id: chromeId,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book_rounded, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rossi Workspace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      state?.themeMode.name.toUpperCase() ?? 'SYSTEM',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: VenirePreviewTarget(
                  id: themeId,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Row(
                          spacing: 6,
                          children: [
                            _SwatchDot(scheme.primary),
                            _SwatchDot(scheme.secondary),
                            _SwatchDot(scheme.tertiary),
                          ],
                        ),
                        Text(
                          'MD3 Expressive',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VenirePreviewTarget(
                  id: motionId,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        M3EShapeContainer(
                          kind: M3EShapeKind.cookie7Sided,
                          width: 34,
                          height: 34,
                          color: scheme.tertiary,
                          child: Center(
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: scheme.onTertiary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            state?.expressiveShapeStyle.label ?? 'Expressive',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: scheme.onTertiaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          VenirePreviewTarget(
            id: langId,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.translate_rounded,
                    size: 16,
                    color: scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state?.localeFollowsSystem == false
                          ? state!.locale.toLanguageTag()
                          : 'System Locale · Typography',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RossiToastLivePreview extends StatelessWidget {
  const _RossiToastLivePreview({required this.panels});

  final List<RossiStagePanel> panels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final toast = context.watch<GlobalSettingCubit?>()?.state.toastSetting;
    final posId = panels.isNotEmpty ? panels[0].id : 'toast.card_0';
    final behaviorId = panels.length > 1 ? panels[1].id : posId;
    final styleId = panels.length > 2 ? panels[2].id : posId;

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        height: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: VenirePreviewTarget(
                id: posId,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    toast?.position.label ?? 'Toast Stage',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: VenirePreviewTarget(
                id: styleId,
                child: Opacity(
                  opacity: ((toast?.opacityPercent ?? 95) / 100.0).clamp(
                    0.3,
                    1.0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            if (toast?.showIcon ?? true)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                            Flexible(
                              child: Text(
                                'Rossi Toast Preview',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            if (toast?.showCloseButton ?? true)
                              Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: scheme.onPrimaryContainer,
                              ),
                          ],
                        ),
                        if (toast?.showProgressBar ?? true)
                          VenirePreviewTarget(
                            id: behaviorId,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: 0.65,
                                minHeight: 4,
                                backgroundColor: scheme.onPrimaryContainer
                                    .withValues(alpha: 0.16),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  scheme.primary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwatchDot extends StatelessWidget {
  const _SwatchDot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
