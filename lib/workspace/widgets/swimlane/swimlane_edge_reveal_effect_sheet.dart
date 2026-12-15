import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/cubit/workspace_state.dart';
import 'package:zephyr/workspace/model/workspace_interaction_settings.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/model/workspace_layout_snapshot.dart';
import 'package:zephyr/workspace/service/workspace_layout_bridge.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_effect_sheet_body.dart';

export 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_effect_sheet_body.dart';

/// 泳道边缘悬停动效的局部实时自定义面板（参考 Ptilo 详情页实时自定义面板）。
///
/// 无需跳转设置页：
/// - 在泳道工作区内右键动效指示器或从泳道「更多」菜单即可就地呼出；
/// - 调整样式、尺寸、点击立即切换、指针跟随与驻留延时均即刻生效并持久化；
/// - 同时作为设置页的组件自治委托入口复用，避免两套配置界面漂移。
Future<void> showSwimlaneEdgeRevealEffectSheet(
  BuildContext context, {
  WorkspaceCubit? cubit,
}) {
  return VenireAdaptiveSheet.show<void>(
    context: context,
    detents: const [0.74, 0.94],
    builder: (sheetCtx, scrollController) => VenireExpressiveThemeBridge(
      child: cubit != null
          ? BlocProvider<WorkspaceCubit>.value(
              value: cubit,
              child: _CubitBackedEdgeRevealSheetBody(
                scrollController: scrollController,
              ),
            )
          : _BridgeBackedEdgeRevealSheetBody(
              scrollController: scrollController,
            ),
    ),
  );
}

class _CubitBackedEdgeRevealSheetBody extends StatelessWidget {
  const _CubitBackedEdgeRevealSheetBody({this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WorkspaceCubit, WorkspaceState>(
      buildWhen: (prev, next) =>
          prev.interaction.edgeRevealEffect !=
              next.interaction.edgeRevealEffect ||
          prev.interaction.edgeRevealDelayMs !=
              next.interaction.edgeRevealDelayMs ||
          prev.layout.lanes != next.layout.lanes,
      builder: (context, state) {
        final cubit = context.read<WorkspaceCubit>();
        return SwimlaneEdgeRevealEffectSheetBody(
          scrollController: scrollController,
          interaction: state.interaction,
          leftLaneTitle:
              state.layout.lanes[LaneId.left]?.title ??
              t.settings.revealEdgeLeft,
          rightLaneTitle:
              state.layout.lanes[LaneId.right]?.title ??
              t.settings.revealEdgeRight,
          onInteractionChanged: cubit.setInteraction,
          onClose: () => Navigator.of(context).maybePop(),
        );
      },
    );
  }
}

class _BridgeBackedEdgeRevealSheetBody extends StatefulWidget {
  const _BridgeBackedEdgeRevealSheetBody({this.scrollController});

  final ScrollController? scrollController;

  @override
  State<_BridgeBackedEdgeRevealSheetBody> createState() =>
      _BridgeBackedEdgeRevealSheetBodyState();
}

class _BridgeBackedEdgeRevealSheetBodyState
    extends State<_BridgeBackedEdgeRevealSheetBody> {
  WorkspaceLayoutSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final snapshot = await WorkspaceLayoutBridge.instance.read();
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
  }

  void _updateInteraction(WorkspaceInteractionSettings next) {
    final current = _snapshot;
    if (current == null) return;
    setState(() => _snapshot = current.copyWithInteraction(next));
    unawaited(WorkspaceLayoutBridge.instance.write(interaction: next));
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    if (snapshot == null) {
      return const SizedBox(
        height: 220,
        child: Center(child: M3ELoadingIndicator()),
      );
    }
    return SwimlaneEdgeRevealEffectSheetBody(
      scrollController: widget.scrollController,
      interaction: snapshot.interaction,
      leftLaneTitle:
          snapshot.layout.lanes[LaneId.left]?.title ??
          t.settings.revealEdgeLeft,
      rightLaneTitle:
          snapshot.layout.lanes[LaneId.right]?.title ??
          t.settings.revealEdgeRight,
      onInteractionChanged: _updateInteraction,
      onClose: () => Navigator.of(context).maybePop(),
    );
  }
}
