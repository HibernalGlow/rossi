import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/cubit/workspace_state.dart';
import 'package:zephyr/workspace/model/workspace_mode.dart';
import 'package:zephyr/workspace/model/workspace_pointer_mode.dart';
import 'package:zephyr/workspace/model/workspace_reveal_zones.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 工作台顶栏的**两种形态** —— 区别不在长相，在**它占不占地方**。
///
/// 判据是「这个平台有没有鼠标指针」，不是「名字里带不带 desk」：
/// 带触摸屏的 Windows 笔记本仍然有指针，手机浏览器没有。
enum WorkspaceTopChromeMode {
  /// **有指针的平台（桌面）**：悬停揭示。内容从顶上铺满，顶栏叠在内容之上、
  /// 默认不可见也不吃鼠标，鼠标贴到窗口最顶端才淡入。
  ///
  /// 桌面端这么做是有原因的：泳道模式下每条泳道已经自带栏头，工作台再压一条
  /// **常驻**顶栏就是第二层顶栏（上面还叠着 macOS / Windows 原生标题栏）。
  reveal,

  /// **没有指针的平台（触摸屏）**：常驻。顶栏在**正常流**里占一行，
  /// 内容从它下面开始。
  ///
  /// 触摸屏上 `reveal` 等于**没有出口**：`MouseRegion` 永远不触发，
  /// 而工作台这一整页没有系统返回按钮
  /// （`Esc` 只在键盘上存在）。所以那边必须常驻。
  persistent;

  /// 按平台给出形态。
  ///
  /// 用 `defaultTargetPlatform` 而不是 `dart:io` 的 `Platform.isMacOS`：
  /// 它是 Flutter 对「这个平台是什么」的正式回答（web 也走这一套 ——
  /// `defaultTargetPlatform` 在浏览器里按宿主系统给答案，手机浏览器 ⇒ 常驻、
  /// 桌面浏览器 ⇒ 揭示），而且判据能用 `debugDefaultTargetPlatformOverride`
  /// 把两种形态都跑一遍，`Platform` 在测试里改不动。
  ///
  /// 映射本身交给 [WorkspacePointerMode.forTargetPlatform] —— 「有没有指针」这件事
  /// 在工作台里不止顶栏一处要问（还有泳道的边缘揭示与切换轨），两处各写一遍
  /// `switch` 迟早会在某个平台上分叉。
  static WorkspaceTopChromeMode forTargetPlatform(TargetPlatform platform) {
    return switch (WorkspacePointerMode.forTargetPlatform(platform)) {
      WorkspacePointerMode.hover => WorkspaceTopChromeMode.reveal,
      WorkspacePointerMode.touchOnly => WorkspaceTopChromeMode.persistent,
    };
  }
}

/// 工作台顶栏**本体**（两种形态共用同一份内容）。
///
/// 放的是工作台级别的事：退出 / 当前书名 / 关闭当前漫画 / 切换模式 / 重置布局。
/// 泳道那些事（折叠 / 次序 / 独占 / 宽度）在**泳道栏头**里，不在这儿。
///
/// [mode] 只改三件事：
/// - 揭示形态**叠在内容之上**，需要投影把两层分开；常驻形态下面本来就是内容，
///   一条分隔线足够 —— 凭空一条影子反而像「有东西盖着」；
/// - 常驻形态要给**状态栏**让位，而且内边距要加在容器**自己**身上：
///   这样它的底色会铺到状态栏下面。把 `SafeArea` 套在整列外面就不行，
///   状态栏那一条会露出 `Scaffold` 的底色，与顶栏之间出现一道色差；
/// - 揭示形态恒为 [barHeight]（桌面端 `MediaQuery.padding` 为 0），
///   常驻形态总高 = [barHeight] + 状态栏内边距。
class WorkspaceTopChrome extends StatelessWidget {
  const WorkspaceTopChrome({
    super.key,
    required this.mode,
    this.pagedOnTouch = false,
    required this.onExit,
    required this.onResetLayout,
  });

  /// 形态。刻意**不给默认值**：调用方一定知道自己在哪个平台上，
  /// 猜错的表现是「触摸屏上没有出口」——那正是这个参数存在的理由。
  final WorkspaceTopChromeMode mode;
  final bool pagedOnTouch;

  /// 退出工作台（回到进入前的页面）。
  final VoidCallback onExit;

  /// 重置布局。
  ///
  /// 由宿主传入而不是直接调 `cubit.resetLayout`：重置不只是「状态回默认」，
  /// 还要把**磁盘上的那份快照**一并作废 —— 否则重启之后它会被旧快照覆盖回来，
  /// 用户看到的是「重置了，但重启又变回去了」。而磁盘那一层在工作台页面上，
  /// 不在这个顶栏里。
  final VoidCallback onResetLayout;

  /// 顶栏那一行的高度（**不含**常驻形态的状态栏内边距）。
  /// 与泳道栏头同高 —— 揭示时正好接管那一行。
  static const double barHeight = 46;

  /// 触发带高度。**必须矮**：顶栏一出现就盖住泳道栏头，
  /// 触发带太高会让「操作泳道栏头」时顶栏反复闪现。只对 [WorkspaceTopChromeMode.reveal] 有意义。
  static const double triggerHeight = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final floating = mode == WorkspaceTopChromeMode.reveal;

    // 常驻形态给状态栏让位。揭示形态是浮在**桌面**窗口上的，
    // 而桌面端 `MediaQuery.padding` 本来就是 0，不用特判。
    final topInset = floating ? 0.0 : MediaQuery.paddingOf(context).top;

    // 总高**精确**等于 `barHeight + 状态栏内边距`。这一层 `SizedBox` 不是装饰：
    // `BoxDecoration` 的边框会占掉内容盒的 1px（`Container` 把边框宽度算进自己的
    // 内边距），只写 `padding` + `decoration` 的话总高会变成 47 —— 判据量的就是
    // 这一圈矩形（「内容正好从顶栏下面开始」），差 1px 在界面上看不出来，
    // 只有判据抓得住。
    return SizedBox(
      height: barHeight + topInset,
      child: Container(
        padding: EdgeInsets.only(top: topInset),
        decoration: BoxDecoration(
          // 不透明：揭示形态正好叠在泳道栏头那一行上，
          // 采用 MD3E surfaceContainerLow 色彩分层而非扁平纯底。
          color: theme.colorScheme.surfaceContainerLow,
          border: Border(
            bottom: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
          boxShadow: floating
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: BlocBuilder<WorkspaceCubit, WorkspaceState>(
          builder: (context, state) => _buildRow(context, state),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, WorkspaceState state) {
    final theme = Theme.of(context);
    final cubit = context.read<WorkspaceCubit>();
    final isSwimlane = state.mode == WorkspaceMode.swimlane;
    final target = state.readerTarget;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            icon: const GlyphIcon(AppGlyphs.arrowBack, size: 18),
            tooltip: t.workspace.exitWorkspaceHint,
            visualDensity: VisualDensity.compact,
            onPressed: onExit,
          ),
          const SizedBox(width: 6),
          const ExpressiveShapeBadge(
            icon: AppGlyphs.gridPlus,
            seed: 42,
            role: ExpressiveShapeRole.heroDecor,
            size: 28,
            glyphSize: 15,
            tone: ExpressiveTone.primary,
          ),
          const SizedBox(width: 8),
          Text(
            '工作台',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: ShapeDecoration(
              color: theme.colorScheme.secondaryContainer,
              shape: const StadiumBorder(),
            ),
            child: Text(
              pagedOnTouch
                  ? context.t.settings.startupViewSwimlane
                  : isSwimlane
                  ? t.workspace.multiColumnLanes
                  : t.workspace.immersiveWorkhole,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          // 当前在读哪一本 —— 泳道模式有栏头显示书名，四边栏模式只剩这里。
          if (target != null) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                '· ${target.displayTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],

          const Spacer(),

          if (target != null)
            IconButton(
              icon: const GlyphIcon(AppGlyphs.close, size: 18),
              tooltip: t.workspace.closeCurrentComicFull,
              visualDensity: VisualDensity.compact,
              onPressed: cubit.closeReader,
            ),
          if (!pagedOnTouch)
            IconButton(
              icon: GlyphIcon(
                isSwimlane ? AppGlyphs.columnsTwo : AppGlyphs.columnsThree,
                size: 18,
              ),
              tooltip: isSwimlane
                  ? t.workspace.switchToWorkhole
                  : t.workspace.switchToSwimlane,
              visualDensity: VisualDensity.compact,
              onPressed: cubit.toggleMode,
            ),
          IconButton(
            icon: const GlyphIcon(AppGlyphs.reset, size: 18),
            tooltip: t.workspace.resetLayoutHint,
            visualDensity: VisualDensity.compact,
            onPressed: onResetLayout,
          ),
        ],
      ),
    );
  }
}

/// 顶栏的**揭示形态**（桌面）：把 [WorkspaceTopChrome] 做成浮层，
/// 鼠标贴到窗口最顶端才淡入。
///
/// 返回的是一个 `Positioned`，所以**必须**放在 `Stack` 里 —— 这也是它
/// 与 [WorkspaceTopChrome] 分开的原因：本体是个正常流里的盒子，
/// 两种形态各自决定怎么摆它。
///
/// 揭示规则（两段 hover，互不打架）：
/// - 触发带 = 「设置 → 布局」里画的那块**上唤出区**（视口百分比矩形），**垫在顶栏下层**。
///   于是顶栏不可见时鼠标能穿到它、可见时被顶栏接住 —— 顶栏自己也是
///   [MouseRegion]，鼠标从触发带滑到顶栏上时 `_barHover` 立刻接管，
///   不会出现「滑下去就收起来」的抖动。
///   没给唤出区时退回改造前的形态：整条顶边、固定 [WorkspaceTopChrome.triggerHeight] 像素。
/// - 鼠标离开顶栏（往下超过 [WorkspaceTopChrome.barHeight] 或移出窗口）才收起。
class WorkspaceTopChromeReveal extends StatefulWidget {
  const WorkspaceTopChromeReveal({
    super.key,
    required this.onExit,
    required this.onResetLayout,
    this.triggerZone,
  });

  final VoidCallback onExit;
  final VoidCallback onResetLayout;

  /// 上唤出区（视口宽 / 高的百分比）。
  ///
  /// 换算基准是**窗口**而不是这一行的可用宽：触发带要贴在窗口顶边上，
  /// 而它所在的那个 `Positioned` 本身就横跨整个窗口。
  final WorkspaceRevealZone? triggerZone;

  @override
  State<WorkspaceTopChromeReveal> createState() =>
      _WorkspaceTopChromeRevealState();
}

class _WorkspaceTopChromeRevealState extends State<WorkspaceTopChromeReveal> {
  bool _triggerHover = false;
  bool _barHover = false;

  bool get _visible => _triggerHover || _barHover;

  @override
  Widget build(BuildContext context) {
    final zone = widget.triggerZone;
    final window = MediaQuery.sizeOf(context);
    final px = zone?.toPixels(
      viewportWidth: window.width,
      viewportHeight: window.height,
    );
    final bandHeight = px?.height ?? WorkspaceTopChrome.triggerHeight;
    final bandTop = px?.top ?? 0.0;
    // 唤出区可以画得比顶栏那一行还高（比如整块上半屏）。这一行的容器必须
    // 跟着长高，否则 `Stack` 会把越界的那截裁掉，而裁剪掉的部分**连指针都收不到**
    // —— 界面上表现为「画布上框了上面一半，实际只有贴顶那 10px 有效」。
    final rowHeight = bandTop + bandHeight > WorkspaceTopChrome.barHeight
        ? bandTop + bandHeight
        : WorkspaceTopChrome.barHeight;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SizedBox(
        height: rowHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 触发带（下层）：顶栏不可见时鼠标穿到这里召唤它。
            Positioned(
              top: bandTop,
              left: px?.left ?? 0,
              right: px == null ? 0 : null,
              width: px?.width,
              height: bandHeight,
              child: MouseRegion(
                onEnter: (_) => setState(() => _triggerHover = true),
                onExit: (_) => setState(() => _triggerHover = false),
                child: const SizedBox.expand(),
              ),
            ),

            // 顶栏本体（上层）：不可见时不吃鼠标事件。
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: WorkspaceTopChrome.barHeight,
              child: IgnorePointer(
                ignoring: !_visible,
                child: MouseRegion(
                  onEnter: (_) => setState(() => _barHover = true),
                  onExit: (_) => setState(() => _barHover = false),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    opacity: _visible ? 1 : 0,
                    child: WorkspaceTopChrome(
                      mode: WorkspaceTopChromeMode.reveal,
                      onExit: widget.onExit,
                      onResetLayout: widget.onResetLayout,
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
