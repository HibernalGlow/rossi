import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/ui/ui.dart';

class SearchQueryField extends StatefulWidget {
  const SearchQueryField({
    super.key,
    required this.query,
    this.onSubmitted,
    this.onChanged,
    this.onTap,
    this.autoExpand = false,
    this.editInPlace = false,
    this.animateEntrance = false,
    this.hintText,
    this.semanticLabel,
    this.focusNode,
    this.closeOnSubmit = true,
  });

  final String query;
  final FutureOr<void> Function(String query)? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool autoExpand;

  /// Keep the editor in the toolbar so focusing it preserves the text layout.
  final bool editInPlace;

  /// Fade in the inline field when it replaces the mobile toolbar tabs.
  final bool animateEntrance;
  final String? hintText;
  final String? semanticLabel;

  /// 外部传入的焦点节点。提供后父级可主动聚焦/失焦（如弹窗关闭后恢复键盘）；
  /// 不提供则内部自建自管。
  final FocusNode? focusNode;

  /// 提交（回车）后是否收起浮层。搜索页保持默认 true；
  /// 书架这种希望回车后继续改词的场景传 false。
  final bool closeOnSubmit;

  @override
  State<SearchQueryField> createState() => _SearchQueryFieldState();
}

class _SearchQueryFieldState extends State<SearchQueryField>
    with WidgetsBindingObserver, AutoRouteAwareStateMixin<SearchQueryField> {
  final _targetKey = GlobalKey();
  final _fieldLink = LayerLink();
  late final TextEditingController _controller;
  FocusNode? _internalFocusNode;

  /// 外部节点优先，兼顾节点替换：widget.focusNode 变化时下次访问自动切换，
  /// 内部节点只在真正使用过时才创建、dispose 时只释放内部节点。
  FocusNode get _focusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());
  OverlayEntry? _overlayEntry;
  OverlayState? _overlayState;
  Timer? _autoExpandFallbackTimer;
  bool _isExpanded = false;
  bool _hovered = false;

  /// 最近一次读到的所在 tab 是否活跃。切 tab 时本页不卸载、
  /// 收不到路由回调：桌面端 IndexedStack 只翻转 Visibility
  /// （见 SDK IndexedStack 的 _VisibilityScope），移动端 tab 则被
  /// Offstage 藏起并关掉 TickerMode。任一变假都算切走；
  /// null 表示还没读到过。
  bool? _lastTabActive;

  /// 新路由盖住本页时焦点被抢走（如搜索页输入框 autofocus），
  /// 失焦即收起浮层，否则返回后旧浮层悬在新页上层。
  /// 书架回车（closeOnSubmit=false）焦点不动，不受影响。
  FocusNode? _listenedFocusNode;
  VoidCallback? _focusLossListener;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = TextEditingController(text: widget.query);
    if (widget.autoExpand) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _prepareAutoExpand();
      });
    }
  }

  /// AutoRouteAwareStateMixin.didChangeDependencies 在没有 RouterScope
  ///（如 widget test 里裸 pump）时会抛 RouterScope 断言。
  /// 正常路由栈下照常订阅；裸测只跳过订阅，展开/收起逻辑不受影响。
  @override
  void didChangeDependencies() {
    try {
      super.didChangeDependencies();
    } on FlutterError catch (e) {
      if (!e.message.contains('RouterScope')) {
        rethrow;
      }
    }
    // 切 tab 时本页不卸载、收不到路由回调：桌面端 IndexedStack 翻转
    // Visibility，移动端 Offstage 关掉 TickerMode。任一变假都算切走，
    // 此时收起浮层并失焦。切回时不自动重开，等用户再点搜索框。
    final tabActive =
        TickerMode.valuesOf(context).enabled && Visibility.of(context);
    if (_lastTabActive == true && !tabActive) {
      _cancelPendingExpand();
      _hideOverlay();
    }
    _lastTabActive = tabActive;
  }

  @override
  void didUpdateWidget(covariant SearchQueryField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isExpanded && oldWidget.query != widget.query) {
      _setControllerText(widget.query);
    }
    if (!oldWidget.autoExpand && widget.autoExpand) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _prepareAutoExpand();
      });
    }
  }

  /// 浮层打开时监听文本框失焦：被新路由抢走焦点即收起。
  /// 用 listener 而不用 Focus 包一层——Focus 会新建 scope 并把
  /// 同一个 FocusNode 当子节点挂进去，框架断言 child != parent 直接炸。
  void _watchFocusLoss() {
    final node = _focusNode;
    if (_listenedFocusNode == node) {
      return;
    }
    _unwatchFocusLoss();
    _listenedFocusNode = node;
    _focusLossListener = () {
      if (!node.hasFocus && _isExpanded && mounted) {
        // 失焦可能是焦点树整体拆掉（如路由 pop 过程中的 unfocus），
        // 直接 dismiss 会在 frame 回调里二次触焦点导致断言；
        // 排到下一帧，真切页才收，假抖动回来还展开着。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_isExpanded || _focusNode.hasFocus) {
            return;
          }
          _dismissOverlay();
        });
      }
    };
    node.addListener(_focusLossListener!);
  }

  void _unwatchFocusLoss() {
    final node = _listenedFocusNode;
    final listener = _focusLossListener;
    _listenedFocusNode = null;
    _focusLossListener = null;
    if (node != null && listener != null) {
      node.removeListener(listener);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelPendingExpand();
    _removeOverlay();
    _unwatchFocusLoss();
    _controller.dispose();
    _internalFocusNode?.dispose();
    _internalFocusNode = null;
    super.dispose();
  }

  void _setControllerText(String value) {
    if (_controller.text == value) {
      return;
    }
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  Animation<double>? _routeAnimation;
  AnimationStatusListener? _routeAnimationListener;

  void _cancelPendingExpand() {
    _autoExpandFallbackTimer?.cancel();
    _autoExpandFallbackTimer = null;
    if (_routeAnimation != null && _routeAnimationListener != null) {
      _routeAnimation!.removeStatusListener(_routeAnimationListener!);
      _routeAnimation = null;
      _routeAnimationListener = null;
    }
  }

  void _prepareAutoExpand() {
    if (!mounted ||
        !widget.autoExpand ||
        widget.onTap != null ||
        _isExpanded ||
        _lastTabActive == false) {
      return;
    }
    final route = ModalRoute.of(context);
    final animation = route is PageRoute ? route.animation : null;
    if (animation == null || animation.isCompleted) {
      _openOverlayWhenReady();
      return;
    }

    _routeAnimation = animation;
    _routeAnimationListener = (status) {
      if (status != AnimationStatus.completed ||
          !mounted ||
          _lastTabActive == false) {
        return;
      }
      animation.removeStatusListener(_routeAnimationListener!);
      _routeAnimation = null;
      _routeAnimationListener = null;
      _openOverlayWhenReady();
    };
    animation.addStatusListener(_routeAnimationListener!);

    // A route can finish between the isCompleted check and addStatusListener.
    // Keep the original post-transition behavior, but do not leave the field
    // collapsed if that status change was missed by the listener.
    _autoExpandFallbackTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted || _isExpanded || _lastTabActive == false) {
        return;
      }
      animation.removeStatusListener(_routeAnimationListener!);
      _routeAnimation = null;
      _routeAnimationListener = null;
      _openOverlayWhenReady();
    });
  }

  @override
  void didPushNext() {
    super.didPushNext();
    // 被新路由盖住（push 输入页）：收起浮层，不向父级回写。
    // 浮层挂 tab 内 Overlay 时新页盖住它不可见，但返回时旧浮层还在；
    // 不收的话回来就悬在新页上层。提交已在 push 前写过 cubit，
    // 回写只会把残留半截输入经防抖盖回去。
    _cancelPendingExpand();
    _hideOverlay();
  }

  @override
  void didPop() {
    super.didPop();
    // 本页自己被 pop（如搜索页返回键）：收起浮层。
    // dispose 要等转场结束才跑，不手动关会有残留帧。
    _cancelPendingExpand();
    _hideOverlay();
  }

  @override
  void didPopNext() {
    super.didPopNext();
    if (!widget.autoExpand) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastTabActive == false) {
        return;
      }
      _prepareAutoExpand();
    });
  }

  void _openOverlayWhenReady() {
    if (!mounted || _isExpanded || _lastTabActive == false) {
      return;
    }
    if (_targetRenderBox == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openOverlayWhenReady();
      });
      return;
    }
    _autoExpandFallbackTimer?.cancel();
    _autoExpandFallbackTimer = null;
    _openEditor();
  }

  void _openEditor({bool syncQuery = true}) {
    if (_isExpanded || _lastTabActive == false) {
      return;
    }
    // 点框重开浮层时以外部 query 对齐：展开期间 didUpdateWidget 故意不同步
    // controller，点历史等方式提交后 controller 会落后；重开时补对齐一次。
    // 初次 autoExpand 是 no-op。
    if (syncQuery) {
      _setControllerText(widget.query);
    }
    if (!widget.editInPlace) {
      _overlayState = Overlay.of(context, rootOverlay: false);
      _overlayEntry = OverlayEntry(builder: _buildOverlay);
      _overlayState!.insert(_overlayEntry!);
    }
    setState(() {
      _isExpanded = true;
    });
    _watchFocusLoss();
    if (_focusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isExpanded) {
        _focusNode.requestFocus();
      }
    });
  }

  void _removeOverlay() {
    _unwatchFocusLoss();
    _focusNode.unfocus();
    _overlayEntry?.remove();
    _overlayEntry = null;
    _overlayState = null;
    _isExpanded = false;
  }

  /// 只收视觉浮层，不向父级回写。路由切换（didPushNext/didPop）用：
  /// 提交已在 push 前把 cubit 写成新词，回写只会把残留旧词排上防抖、
  /// 返回后盖掉新词。
  void _hideOverlay() {
    if (!_isExpanded) {
      return;
    }
    _removeOverlay();
    if (mounted) {
      setState(() {});
    }
  }

  RenderBox? get _targetRenderBox {
    final renderObject = _targetKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject;
    }
    return null;
  }

  @override
  void didChangeMetrics() {
    _overlayEntry?.markNeedsBuild();
  }

  Widget _buildOverlay(BuildContext context) {
    // 所在 tab 切走后 State 的 didChangeDependencies 不一定再跑，
    // 但 overlay entry 的 builder 在重建时会重跑；看到 tab 不活跃
    // 就排队收起并返回空占位，不再把输入框画到别的 tab 上层。
    if (_lastTabActive == false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _cancelPendingExpand();
          _hideOverlay();
        }
      });
      return const SizedBox.shrink();
    }
    final target = _targetRenderBox;
    final overlayRenderObject = _overlayState?.context.findRenderObject();
    if (target == null ||
        overlayRenderObject is! RenderBox ||
        !overlayRenderObject.hasSize) {
      return const SizedBox.shrink();
    }

    final top = target
        .localToGlobal(Offset.zero, ancestor: overlayRenderObject)
        .dy;
    final maxHeight = math.max(
      1.0,
      overlayRenderObject.size.height - top - 8.0,
    );

    return Positioned(
      left: 0,
      top: 0,
      width: target.size.width,
      child: CompositedTransformFollower(
        link: _fieldLink,
        showWhenUnlinked: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            child: _buildEditor(context),
          ).withWindowsWheel(),
        ),
      ),
    );
  }

  void _closeOverlay() {
    if (!_isExpanded) {
      return;
    }
    widget.onChanged?.call(_controller.text);
    _removeOverlay();
    if (mounted) {
      setState(() {});
    }
  }

  /// 用户主动关浮层（点 ×/关闭、点外部）：同时取消待触发的 autoExpand，
  /// 否则 600ms 兜底定时器会在路由动画后把浮层又弹出来。
  void _dismissOverlay() {
    _cancelPendingExpand();
    _closeOverlay();
  }

  void _submit() {
    final query = _controller.text;
    _cancelPendingExpand();
    if (widget.closeOnSubmit) {
      _removeOverlay();
      if (mounted) {
        setState(() {});
      }
    }
    widget.onSubmitted?.call(query);
  }

  void _clear() {
    if (_controller.text.isEmpty) {
      return;
    }
    _controller.clear();
    // 清空也是关键词变化，同步给父级，否则列表还按旧词过滤。
    widget.onChanged?.call('');
  }

  TextStyle _queryStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodyLarge!.copyWith(
        fontSize: context.calmMetrics.sectionTitle,
        height: 1.2,
        letterSpacing: 0,
        leadingDistribution: TextLeadingDistribution.even,
      );

  Widget _buildCollapsedField(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final isEmpty = widget.query.isEmpty;

    // 结果页的入口与两侧按钮等高，透明区域也可点按。
    final compact = widget.onTap != null && m.isPhone;
    final visualHeight = compact
        ? m.iconButtonSize
        : (m.isMobile ? 48.0 : 44.0);
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      constraints: BoxConstraints(minHeight: visualHeight),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _hovered ? c.surfaceHover : c.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _hovered
              ? c.accentBorder
              : c.accentBorder.withValues(alpha: 0),
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: m.isMobile ? 20 : 17,
            color: isEmpty ? c.text3 : c.text2,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isEmpty ? (widget.hintText ?? t.search.searchHint) : widget.query,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              strutStyle: calmStrut(m.sectionTitle),
              style: _queryStyle(context)
                  .copyWith(color: isEmpty ? c.text3 : c.text),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: widget.semanticLabel ?? widget.hintText ?? t.search.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap ?? _openEditor,
          child: compact
              ? ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: Center(heightFactor: 1, child: pill),
                )
              : pill,
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    Widget field = TextFieldTapRegion(
      // TextField 内部的选词菜单、复制粘贴手柄等也在 EditableText 组里；
      // 同组点按不算 outside，不触发 _dismissOverlay，菜单才点得开。
      // 真正点到浮层外部仍走 onTapOutside 收起。
      onTapOutside: _isExpanded ? (_) => _dismissOverlay() : null,
      child: Material(
        color: _isExpanded ? c.surface : c.surface2,
        animateColor: widget.editInPlace,
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        elevation: _isExpanded ? 6 : 0,
        shadowColor: c.shadowColor.withValues(alpha: 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: _isExpanded
                ? c.accentBorder
                : c.accentBorder.withValues(alpha: 0),
            width: 1.4,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.only(left: 14, right: 5),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: m.isMobile ? 48 : 44),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.search_rounded,
                  size: m.isMobile ? 20 : 17,
                  color: c.text3,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    autofocus: !widget.editInPlace,
                    // 多行展示 + 回车即搜：keyboardType 必须用 text，不能用 multiline。
                    // multiline 会让 Android IME 直接忽略 textInputAction.search、
                    // 把回车当换行（且各家输入法行为不一致），这就是 a45ae20 回退单行的原因；
                    // 但单行只能显示一行，长词只能左右滚，展示需求就没了。
                    // text + maxLines 6：engine 下发 inputType=TYPE_CLASS_TEXT
                    // （无 MULTILINE flag）+ imeOptions=actionSearch，
                    // 软键盘回车即 search（桌面端硬件回车同样走 performAction）；
                    // 长文本靠软换行撑到最多 6 行展示，singleLineFormatter 只拦硬换行
                    // （粘贴带 \n 时），不影响软换行。
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.search,
                    minLines: 1,
                    maxLines: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.singleLineFormatter,
                    ],
                    textAlignVertical: TextAlignVertical.center,
                    onChanged: widget.onChanged,
                    // 书架提交后还要继续编辑，避免 IME 的默认完成动作先移走焦点。
                    onEditingComplete: widget.closeOnSubmit ? null : () {},
                    onSubmitted: (_) => _submit(),
                    strutStyle: calmStrut(m.sectionTitle),
                    style: _queryStyle(context).copyWith(color: c.text),
                    decoration: InputDecoration.collapsed(
                      hintText: widget.hintText ?? t.search.searchHint,
                      hintStyle: _queryStyle(context).copyWith(color: c.text3),
                    ).copyWith(visualDensity: VisualDensity.standard),
                  ),
                ),
                Visibility(
                  visible: _isExpanded,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, _) => CalmIconButton(
                      icon: value.text.isEmpty
                          ? Icons.close_rounded
                          : Icons.clear_rounded,
                      tooltip: value.text.isEmpty
                          ? t.common.close
                          : t.common.clear,
                      onPressed: value.text.isEmpty ? _dismissOverlay : _clear,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.editInPlace) {
      field = Focus(
        canRequestFocus: false,
        onFocusChange: (focused) {
          if (focused && _focusNode.hasFocus) _openEditor(syncQuery: false);
        },
        child: GestureDetector(onTap: _focusNode.requestFocus, child: field),
      );
      if (!widget.animateEntrance) return field;
    }
    return TweenAnimationBuilder<double>(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: field,
    );
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      key: _targetKey,
      link: _fieldLink,
      child: widget.editInPlace
          ? Semantics(label: widget.semanticLabel, child: _buildEditor(context))
          : _buildCollapsedField(context),
    );
  }
}

@Preview(name: 'Search query field', group: 'Search')
Widget searchQueryFieldPreview() {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SearchQueryField(
            query: 'parody.chou kag...',
            hintText: 'Search...',
            onSubmitted: _previewNoop,
          ),
        ),
      ),
    ),
  );
}

void _previewNoop(String _) {}
