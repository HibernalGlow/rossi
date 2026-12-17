import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_browser/venire_browser.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_browser_lane.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/widgets/expressive/expressive_icon_button.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/workspace/mobile/mobile_continue_deck.dart';
import 'package:zephyr/workspace/mobile/mobile_insights_bento.dart';
import 'package:zephyr/workspace/mobile/mobile_quick_panels_grid.dart';
import 'package:zephyr/workspace/mobile/mobile_tools_pod.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';

/// 移动端**工作台首页**（Breeze Desk 2.0 · MD3 Expressive Bento）。
///
/// 布局结构：
/// - 保护系统状态栏的轻量顶栏（返回独立钮 + 大标题/日期 + 全局搜索独立钮）；
/// - 模块 A [MobileContinueDeck]：横向续读卡带（真实封面 + 一键直读）；
/// - 模块 B [MobileQuickPanelsLive]：4 面板非对称 Bento 快达矩阵（文件/收藏/下载/图源）；
/// - 模块 C [MobileInsightsBento]：非对称阅读洞察卡 + 可点选 12 周热力条；
/// - 模块 D [MobileToolsPod]：轻量阅读工具快捷舱（开关即生效 + 居中悬浮配置卡）。
///
/// 展台/平板（`≥ 760` 逻辑宽）：左右 `11:9` 不对称双列 Bento，一屏尽览核心任务。
@RoutePage()
class WorkspaceMobileHomePage extends StatefulWidget {
  const WorkspaceMobileHomePage({super.key});

  static const double _kStandBreakpoint = 760;

  @override
  State<WorkspaceMobileHomePage> createState() =>
      _WorkspaceMobileHomePageState();
}

class _WorkspaceMobileHomePageState extends State<WorkspaceMobileHomePage> {
  late final Stream<List<UnifiedComicHistory>> _historyStream;
  int _downloadCount = 0;

  @override
  void initState() {
    super.initState();
    _historyStream = database.histories.watchActive().map(_dedupeByComicId);
    unawaited(_refreshDownloadCount());
  }

  Future<void> _refreshDownloadCount() async {
    try {
      final count = await database.downloads.count();
      if (mounted) setState(() => _downloadCount = count);
    } catch (_) {}
  }

  static List<UnifiedComicHistory> _dedupeByComicId(
    List<UnifiedComicHistory> items,
  ) {
    final seen = <String>{};
    final unique = <UnifiedComicHistory>[];
    for (final item in items) {
      if (seen.add(item.comicId)) {
        unique.add(item);
      }
    }
    return unique;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ActionBubbleRegion(
          child: StreamBuilder<List<UnifiedComicHistory>>(
            stream: _historyStream,
            builder: (context, snapshot) {
              final records = snapshot.data ?? const <UnifiedComicHistory>[];
              return LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      constraints.maxWidth >=
                      WorkspaceMobileHomePage._kStandBreakpoint;
                  final continueDeck = MobileStaggeredEntrance(
                    index: 0,
                    child: MobileContinueDeck(records: records, wide: wide),
                  );
                  final quickPanels = MobileStaggeredEntrance(
                    index: 1,
                    child: MobileQuickPanelsLive(downloadCount: _downloadCount),
                  );
                  final insights = MobileStaggeredEntrance(
                    index: 2,
                    child: MobileInsightsBento(downloadCount: _downloadCount),
                  );
                  final tools = const MobileStaggeredEntrance(
                    index: 3,
                    child: MobileToolsPod(),
                  );

                  return CustomScrollView(
                    slivers: [
                      const SliverToBoxAdapter(child: _MobileWorkspaceTopBar()),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        sliver: SliverToBoxAdapter(
                          child: wide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 11,
                                      child: Column(
                                        children: [
                                          continueDeck,
                                          const SizedBox(height: 16),
                                          quickPanels,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      flex: 9,
                                      child: Column(
                                        children: [
                                          insights,
                                          const SizedBox(height: 16),
                                          tools,
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    continueDeck,
                                    const SizedBox(height: 16),
                                    quickPanels,
                                    const SizedBox(height: 16),
                                    insights,
                                    const SizedBox(height: 16),
                                    tools,
                                  ],
                                ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 轻量顶栏：保留系统状态栏，独立形态 Expressive 操作钮（返回 + 全局搜索）。
class _MobileWorkspaceTopBar extends StatelessWidget {
  const _MobileWorkspaceTopBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canPop = Navigator.of(context).canPop();
    final now = DateTime.now();
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final dateText =
        '${now.month} 月 ${now.day} 日 · 周${weekdays[now.weekday - 1]}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          if (canPop) ...[
            ExpressiveIconButton(
              glyph: AppGlyphs.backFor(theme.platform),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              size: 40,
              shape: ExpressiveButtonShape.circle,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.workspace.workspaceHome,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  dateText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ExpressiveIconButton(
            glyph: AppGlyphs.globe,
            tooltip: browserLabel(context),
            shape: ExpressiveButtonShape.circle,
            onPressed: () => openRossiBrowser(context),
          ),
          ExpressiveIconButton(
            glyph: AppGlyphs.search,
            tooltip: t.common.search,
            size: 40,
            shape: ExpressiveButtonShape.cookie4Sided,
            onPressed: () => context.pushRoute(
              SearchRoute(
                searchState: SearchStates.initial(),
                aggregateMode: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
