import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/notify/notify_topic.dart';

typedef RossiSettingsScenePanel = ({
  String id,
  IconData icon,
  String title,
  String value,
  Widget child,
});

enum _RossiSceneKind {
  contextMenu,
  notifications,
  reader,
  eink,
  files,
  bookshelf,
  storage,
  permissions,
  cloud,
  workspace,
  network,
  behavior,
  performance,
  debug,
  about,
  imageTools,
  moduleSwitcher,
  generic,
}

const _sceneByPageId = <String, _RossiSceneKind>{
  'contextMenu': _RossiSceneKind.contextMenu,
  'notify': _RossiSceneKind.notifications,
  'reader': _RossiSceneKind.reader,
  'eink': _RossiSceneKind.eink,
  'files': _RossiSceneKind.files,
  'bookshelf': _RossiSceneKind.bookshelf,
  'storage': _RossiSceneKind.storage,
  'permissions': _RossiSceneKind.permissions,
  'sync': _RossiSceneKind.cloud,
  'backup': _RossiSceneKind.cloud,
  'workspace': _RossiSceneKind.workspace,
  'swimlane_panel': _RossiSceneKind.workspace,
  'network': _RossiSceneKind.network,
  'behavior': _RossiSceneKind.behavior,
  'performance': _RossiSceneKind.performance,
  'debug': _RossiSceneKind.debug,
  'about': _RossiSceneKind.about,
  'upscale': _RossiSceneKind.imageTools,
  'ocr': _RossiSceneKind.imageTools,
  'venireWorkspace': _RossiSceneKind.moduleSwitcher,
};

/// Builds a Rossi-specific application scene for the shared settings editor.
/// Every visible row remains an anchor to the existing settings group.
Widget? buildRossiSettingsPreviewScene(
  BuildContext context, {
  required String pageId,
  required List<RossiSettingsScenePanel> panels,
}) {
  final kind = _sceneByPageId[pageId];
  if (kind == null || panels.isEmpty) return null;
  final state = context.watch<GlobalSettingCubit?>()?.state;
  final title = panels.first.title;
  return VenirePreviewStage(
    title: title,
    icon: panels.first.icon,
    framed: false,
    stagePadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    stage: _RossiSettingsScene(kind: kind, panels: panels, state: state),
  );
}

class _RossiSettingsScene extends StatelessWidget {
  const _RossiSettingsScene({
    required this.kind,
    required this.panels,
    required this.state,
  });

  final _RossiSceneKind kind;
  final List<RossiSettingsScenePanel> panels;
  final GlobalSettingState? state;

  String? get _status {
    if (kind == _RossiSceneKind.contextMenu) {
      final count =
          state?.contextMenuSetting.scopes.values
              .where((layout) => !layout.isPristine)
              .length ??
          0;
      return count == 0
          ? t.contextMenu.nothingCustomized
          : t.contextMenu.customizedCount(count: count);
    }
    if (kind == _RossiSceneKind.files) {
      final path = state?.fileManagerSetting.homePath;
      if (path == null) return null;
      return path.isEmpty ? t.settings.fileManagerHomePathEmpty : path;
    }
    if (kind == _RossiSceneKind.notifications) {
      final setting = state?.notifySetting;
      if (setting == null) return null;
      if (!setting.enabled) return t.settings.notifySummaryMasterOff;
      final disabledCount = NotifyTopic.ambientTopics
          .where((topic) => !topic.enabledIn(setting))
          .length;
      return disabledCount == 0
          ? t.settings.notifySummaryAllOn
          : t.settings.notifySummaryOffCount(count: disabledCount);
    }
    final enabled = switch (kind) {
      _RossiSceneKind.eink => state?.eInkSetting.enabled,
      _RossiSceneKind.network =>
        state == null
            ? null
            : state!.dohSetting.enabled || state!.proxySetting.enabled,
      _RossiSceneKind.cloud =>
        state?.syncSetting.syncServiceType != null
            ? state!.syncSetting.syncServiceType != SyncServiceType.none
            : null,
      _RossiSceneKind.workspace => state?.startWithWorkspace,
      _RossiSceneKind.debug => state?.enableMemoryDebug,
      _ => null,
    };
    if (enabled == null) return null;
    return enabled ? t.common.enabled : t.common.disabled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = panels.first.title;
    final status = _status;

    return VenireSurfaceCard(
      variant: VenireSurfaceVariant.tonal,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              M3EShapeContainer(
                kind: M3EShapeKind.cookie7Sided,
                width: 36,
                height: 36,
                color: scheme.primaryContainer,
                child: Center(
                  child: Icon(
                    _sceneIcon,
                    size: 19,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (status != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: ShapeDecoration(
                    color: scheme.secondaryContainer,
                    shape: VenireShapes.pillShape,
                  ),
                  child: Text(
                    status,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _RossiSceneIllustration(kind: kind, state: state, panels: panels),
          if (panels.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final panel in panels)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: VenirePreviewTarget(
                  id: panel.id,
                  child: _RossiSceneSettingRow(panel: panel),
                ),
              ),
          ],
        ],
      ),
    );
  }

  IconData get _sceneIcon => switch (kind) {
    _RossiSceneKind.contextMenu => Icons.touch_app_rounded,
    _RossiSceneKind.notifications => Icons.notifications_active_rounded,
    _RossiSceneKind.reader => Icons.menu_book_rounded,
    _RossiSceneKind.eink => Icons.invert_colors_rounded,
    _RossiSceneKind.files => Icons.folder_open_rounded,
    _RossiSceneKind.bookshelf => Icons.auto_stories_rounded,
    _RossiSceneKind.storage => Icons.storage_rounded,
    _RossiSceneKind.permissions => Icons.security_rounded,
    _RossiSceneKind.cloud => Icons.cloud_sync_rounded,
    _RossiSceneKind.workspace => Icons.view_kanban_rounded,
    _RossiSceneKind.network => Icons.hub_rounded,
    _RossiSceneKind.behavior => Icons.dashboard_rounded,
    _RossiSceneKind.performance => Icons.monitor_heart_rounded,
    _RossiSceneKind.debug => Icons.terminal_rounded,
    _RossiSceneKind.about => Icons.info_outline_rounded,
    _RossiSceneKind.imageTools => Icons.image_search_rounded,
    _RossiSceneKind.moduleSwitcher => Icons.grid_view_rounded,
    _RossiSceneKind.generic => panels.first.icon,
  };
}

class _RossiSceneSettingRow extends StatelessWidget {
  const _RossiSceneSettingRow({required this.panel});

  final RossiSettingsScenePanel panel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return VenireSurfaceCard(
      variant: VenireSurfaceVariant.filled,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      pressFeedback: false,
      child: Row(
        children: [
          Icon(panel.icon, size: 17, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              panel.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          if (panel.value.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              panel.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(width: 5),
          Icon(Icons.chevron_right_rounded, size: 17, color: scheme.outline),
        ],
      ),
    );
  }
}

class _RossiSceneIllustration extends StatelessWidget {
  const _RossiSceneIllustration({
    required this.kind,
    required this.state,
    required this.panels,
  });

  final _RossiSceneKind kind;
  final GlobalSettingState? state;
  final List<RossiSettingsScenePanel> panels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = [
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
    ];
    final icons = panels.take(3).map((panel) => panel.icon).toList();
    final image = switch (kind) {
      _RossiSceneKind.contextMenu => _contextActionPreview(
        context,
        tones,
        icons,
      ),
      _RossiSceneKind.notifications => _notificationPreview(context),
      _RossiSceneKind.reader ||
      _RossiSceneKind.eink => _readerPreview(context, tones),
      _RossiSceneKind.files => _fileListPreview(context, tones, icons),
      _RossiSceneKind.bookshelf => _cardShelfPreview(context, tones, icons),
      _RossiSceneKind.storage ||
      _RossiSceneKind.performance => _metricPreview(context, tones),
      _RossiSceneKind.permissions ||
      _RossiSceneKind.debug => _systemListPreview(context, tones, icons),
      _RossiSceneKind.cloud ||
      _RossiSceneKind.network => _connectionPreview(context, tones),
      _RossiSceneKind.workspace => _workspacePreview(context, tones, icons),
      _RossiSceneKind.behavior ||
      _RossiSceneKind.moduleSwitcher => _launchPreview(context, tones, icons),
      _RossiSceneKind.imageTools => _imageToolsPreview(context, tones),
      _RossiSceneKind.about => _aboutPreview(context, tones),
      _RossiSceneKind.generic => _systemListPreview(context, tones, icons),
    };

    if (kind == _RossiSceneKind.eink && (state?.eInkSetting.enabled ?? false)) {
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: image,
      );
    }
    return image;
  }

  Widget _contextActionPreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Column(
      children: [
        for (var i = 0; i < 3; i++)
          _PreviewLine(
            icon: i < icons.length ? icons[i] : Icons.more_horiz_rounded,
            tone: tones[i % tones.length],
            selected: i == 0,
          ),
      ],
    ),
  );

  Widget _notificationPreview(BuildContext context) {
    final setting = state?.notifySetting ?? const NotifySettingState();
    final scheme = Theme.of(context).colorScheme;
    return _ScenePanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final topic in NotifyTopic.ambientTopics.take(4))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    topic.enabledIn(setting)
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_rounded,
                    size: 17,
                    color: topic.enabledIn(setting)
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      topic.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  Text(
                    topic.enabledIn(setting)
                        ? t.common.enabled
                        : t.common.disabled,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: topic.enabledIn(setting)
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _readerPreview(BuildContext context, List<Color> tones) {
    final scheme = Theme.of(context).colorScheme;
    return _ScenePanel(
      child: Row(
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 0.78,
              child: VenireSurfaceCard(
                variant: VenireSurfaceVariant.filled,
                padding: const EdgeInsets.all(9),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Align(
                        alignment: i.isEven
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Container(
                          width: i.isOdd ? 54 : 82,
                          height: 5,
                          decoration: ShapeDecoration(
                            color: i == 0 ? tones.first : scheme.outlineVariant,
                            shape: VenireShapes.pillShape,
                          ),
                        ),
                      ),
                    Icon(Icons.auto_stories_rounded, color: scheme.primary),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: AspectRatio(
              aspectRatio: 0.78,
              child: VenireSurfaceCard(
                variant: VenireSurfaceVariant.elevated,
                padding: const EdgeInsets.all(9),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: i == 3 ? 44 : 74,
                          height: 5,
                          decoration: ShapeDecoration(
                            color: scheme.outlineVariant,
                            shape: VenireShapes.pillShape,
                          ),
                        ),
                      ),
                    Icon(Icons.menu_book_rounded, color: scheme.secondary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fileListPreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Column(
      children: [
        for (var i = 0; i < 3; i++)
          _PreviewLine(
            icon: i < icons.length ? icons[i] : Icons.folder_rounded,
            tone: tones[i % tones.length],
            selected: i == 1,
          ),
      ],
    ),
  );

  Widget _cardShelfPreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: AspectRatio(
              aspectRatio: 0.74,
              child: VenireSurfaceCard(
                variant: i == 1
                    ? VenireSurfaceVariant.elevated
                    : VenireSurfaceVariant.filled,
                padding: const EdgeInsets.all(8),
                child: Icon(
                  i < icons.length ? icons[i] : Icons.menu_book_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _metricPreview(BuildContext context, List<Color> tones) {
    final scheme = Theme.of(context).colorScheme;
    return _ScenePanel(
      child: Column(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                M3EShapeContainer(
                  kind: M3EShapeKind.clover4Leaf,
                  width: 28,
                  height: 28,
                  color: tones[i % tones.length],
                  child: Icon(
                    Icons.memory_rounded,
                    size: 15,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(VenireShapes.full),
                    child: LinearProgressIndicator(
                      value: 0.34 + i * 0.2,
                      minHeight: 6,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _systemListPreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Column(
      children: [
        for (var i = 0; i < 3; i++)
          _PreviewLine(
            icon: i < icons.length ? icons[i] : Icons.settings_rounded,
            tone: tones[i % tones.length],
          ),
      ],
    ),
  );

  Widget _connectionPreview(BuildContext context, List<Color> tones) {
    final scheme = Theme.of(context).colorScheme;
    return _ScenePanel(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ConnectionNode(icon: Icons.phone_android_rounded, color: tones[0]),
          Icon(Icons.arrow_forward_rounded, color: scheme.outline),
          _ConnectionNode(icon: Icons.cloud_rounded, color: tones[1]),
          Icon(Icons.arrow_forward_rounded, color: scheme.outline),
          _ConnectionNode(icon: Icons.storage_rounded, color: tones[2]),
        ],
      ),
    );
  }

  Widget _workspacePreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: Column(
              children: [
                _PreviewLine(
                  icon: i < icons.length ? icons[i] : Icons.view_kanban_rounded,
                  tone: tones[i % tones.length],
                  dense: true,
                ),
                const SizedBox(height: 6),
                for (var j = 0; j < 2; j++)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: VenireSurfaceCard(
                      variant: VenireSurfaceVariant.filled,
                      padding: const EdgeInsets.all(8),
                      pressFeedback: false,
                      child: SizedBox(
                        width: double.infinity,
                        height: 5,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: Theme.of(context).colorScheme.outlineVariant,
                            shape: VenireShapes.pillShape,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget _launchPreview(
    BuildContext context,
    List<Color> tones,
    List<IconData> icons,
  ) => _ScenePanel(
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: VenireSurfaceCard(
              variant: i == 0
                  ? VenireSurfaceVariant.elevated
                  : VenireSurfaceVariant.filled,
              padding: const EdgeInsets.symmetric(vertical: 14),
              pressFeedback: false,
              child: Icon(
                i < icons.length ? icons[i] : Icons.grid_view_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _imageToolsPreview(BuildContext context, List<Color> tones) {
    final scheme = Theme.of(context).colorScheme;
    return _ScenePanel(
      child: Row(
        children: [
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: 1.3,
                child: VenireSurfaceCard(
                  variant: VenireSurfaceVariant.filled,
                  padding: EdgeInsets.zero,
                  pressFeedback: false,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      M3EShapeContainer(
                        kind: i == 0
                            ? M3EShapeKind.softBurst
                            : M3EShapeKind.cookie9Sided,
                        color: tones[i],
                        child: Icon(
                          i == 0
                              ? Icons.image_rounded
                              : Icons.text_fields_rounded,
                          color: scheme.primary,
                          size: 28,
                        ),
                      ),
                      if (i == 1)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            width: 2,
                            color: scheme.primary.withValues(alpha: 0.8),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _aboutPreview(BuildContext context, List<Color> tones) => _ScenePanel(
    child: Center(
      child: M3EShapeContainer(
        kind: M3EShapeKind.cookie12Sided,
        width: 72,
        height: 72,
        color: tones.first,
        child: Icon(
          Icons.menu_book_rounded,
          size: 34,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    ),
  );
}

class _ScenePanel extends StatelessWidget {
  const _ScenePanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return VenireSurfaceCard(
      variant: VenireSurfaceVariant.outlined,
      padding: const EdgeInsets.all(9),
      pressFeedback: false,
      child: child,
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({
    required this.icon,
    required this.tone,
    this.selected = false,
    this.dense = false,
  });

  final IconData icon;
  final Color tone;
  final bool selected;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 2 : 4),
      child: VenireSurfaceCard(
        variant: selected
            ? VenireSurfaceVariant.tonal
            : VenireSurfaceVariant.filled,
        padding: EdgeInsets.symmetric(horizontal: 9, vertical: dense ? 7 : 8),
        pressFeedback: false,
        child: Row(
          children: [
            Icon(icon, size: dense ? 15 : 17, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 5,
                decoration: ShapeDecoration(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  shape: VenireShapes.pillShape,
                ),
              ),
            ),
            const SizedBox(width: 8),
            M3EShapeContainer(
              kind: M3EShapeKind.clover4Leaf,
              width: dense ? 19 : 22,
              height: dense ? 19 : 22,
              color: tone,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionNode extends StatelessWidget {
  const _ConnectionNode({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return M3EShapeContainer(
      kind: M3EShapeKind.cookie7Sided,
      width: 42,
      height: 42,
      color: color,
      child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
    );
  }
}
