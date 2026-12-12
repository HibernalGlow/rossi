import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/registry/workspace_ids.dart';
import 'package:zephyr/workspace/registry/workspace_panel_registry.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

import 'package:venire_design_system/venire_design_system.dart' show VenireDivider;

/// Reader 的**居中悬浮上下文工作台**（移动端宿主）。
///
/// 保持 [showReaderInfoBottomSheet] 出口函数名以零侵入兼容阅读器底栏调用，
/// 视觉与交互升级为 MD3 Expressive 居中悬浮卡片 + 连通胶囊三页签：
/// - 页签 0：**信息**（复用 `WorkspacePanelId.info` 的 5 张信息卡）；
/// - 页签 1：**画质控制**（复用超分 + 画面调节卡，阅读中无需退出即可调参）；
/// - 页签 2：**页面导航**（复用 `WorkspaceCardRegistry.pageList` 快速跳页）。
void showReaderInfoBottomSheet(BuildContext context) {
  final globalCubit = context.read<GlobalSettingCubit>();
  showMobileFloatingWorkbenchDialog<void>(
    context: context,
    maxWidth: 460,
    maxHeightFactor: 0.80,
    builder: (dialogContext) => MultiBlocProvider(
      providers: [
        BlocProvider<GlobalSettingCubit>.value(value: globalCubit),
        BlocProvider<WorkspaceCubit>(create: (_) => WorkspaceCubit()),
      ],
      child: const _ReaderFloatingWorkbench(),
    ),
  );
}

class _ReaderFloatingWorkbench extends StatefulWidget {
  const _ReaderFloatingWorkbench();

  @override
  State<_ReaderFloatingWorkbench> createState() =>
      _ReaderFloatingWorkbenchState();
}

class _ReaderFloatingWorkbenchState extends State<_ReaderFloatingWorkbench> {
  static const _controlCardIds = [
    WorkspaceCardRegistry.superResolution,
    WorkspaceCardRegistry.imageTuning,
  ];

  int _tabIndex = 0;
  final Set<String> _collapsed = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final infoTitle =
        WorkspacePanelRegistry.I.find(WorkspacePanelId.info)?.title ??
        WorkspacePanelId.info;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
          child: Row(
            children: [
              ExpressiveShapeBadge(
                icon: switch (_tabIndex) {
                  0 => AppGlyphs.info,
                  1 => AppGlyphs.sliders,
                  _ => AppGlyphs.cardMedium,
                },
                size: 34,
                glyphSize: 17,
                tone: ExpressiveTone.primary,
                active: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  infoTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                icon: const GlyphIcon(AppGlyphs.close, size: 18),
                tooltip: t.common.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: MobileConnectedPillTabs(
            labels: [
              infoTitle,
              t.workspace.readingTools,
              t.workspace.pageNavigation,
            ],
            icons: const [
              AppGlyphs.info,
              AppGlyphs.wand,
              AppGlyphs.cardMedium,
            ],
            selectedIndex: _tabIndex,
            onSelected: (index) => setState(() => _tabIndex = index),
          ),
        ),
        VenireDivider(
          height: 1,
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: ExpressiveMotion.duration(
              context,
              ExpressiveMotion.spatialDuration,
            ),
            switchInCurve: ExpressiveMotion.spatialCurveOf(context),
            child: KeyedSubtree(
              key: ValueKey(_tabIndex),
              child: switch (_tabIndex) {
                0 => _buildInfoTab(context),
                1 => _buildControlTab(context),
                _ => _buildPageListTab(context),
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoTab(BuildContext context) {
    const board = WorkspaceBoardLayout();
    final cards = WorkspaceCardRegistry.I.cardsForPanel(
      WorkspacePanelId.info,
      board,
    );
    if (cards.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t.workspace.mobileCardUnsupported,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      children: [
        for (final card in cards)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: _buildCard(context, card),
          ),
      ],
    );
  }

  Widget _buildControlTab(BuildContext context) {
    final cards = [
      for (final id in _controlCardIds) ?WorkspaceCardRegistry.I.find(id),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      children: [
        for (final card in cards)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: _buildCard(context, card),
          ),
      ],
    );
  }

  Widget _buildPageListTab(BuildContext context) {
    final def = WorkspaceCardRegistry.I.find(WorkspaceCardRegistry.pageList);
    if (def == null) {
      return Center(
        child: Text(
          t.workspace.mobileCardUnsupported,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
      child: def.builder(
        context,
        WorkspaceCardChrome(
          expanded: true,
          onToggle: () {},
          standalone: true,
          supported: def.supportedHere?.call() ?? true,
          unsupportedHint: def.unsupportedHint,
          widthSpan: def.defaultWidthSpan,
          heightSpan: def.defaultHeightSpan,
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, WorkspaceCardDefinition card) {
    return card.builder(
      context,
      WorkspaceCardChrome(
        expanded: !_collapsed.contains(card.id),
        onToggle: () => setState(() {
          if (!_collapsed.remove(card.id)) {
            _collapsed.add(card.id);
          }
        }),
        index: 0,
        count: 1,
        supported: card.supportedHere?.call() ?? true,
        unsupportedHint: card.unsupportedHint,
        widthSpan: card.defaultWidthSpan,
        heightSpan: card.defaultHeightSpan,
      ),
    );
  }
}
