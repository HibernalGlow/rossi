import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_detail_scope.dart';
import 'package:zephyr/page/setting/common/setting_entry_list.dart';

/// 请求跳转到某个设置页内的特定分组（或具体设置项锚点）。
typedef SettingSectionJumpTarget = VenireSettingSectionJumpTarget;

/// 全局分组跳转信箱：供侧栏子树点击、搜索结果直达、移动端跨路由跳转认领。
ValueNotifier<SettingSectionJumpTarget?> get settingSectionJumpRequest =>
    venireSettingSectionJumpRequest;

void requestSettingSectionJump({
  required String sectionId,
  String? pageId,
  String? entryId,
}) => requestVenireSettingSectionJump(
  sectionId: sectionId,
  pageId: pageId,
  entryId: entryId,
);

Widget? _rossiGlyphIconBuilder(
  BuildContext context,
  VenireSettingSectionSpec spec,
  Color color,
  double size,
) {
  if (spec.iconToken is Glyph) {
    return GlyphIcon(spec.iconToken as Glyph, size: size, color: color);
  }
  return null;
}

/// 页内 Scroll Spy 宿主控制器：底层完全委托给公共包 [VenireSettingPageScrollSpyController]，
/// 仅适配 Rossi 的 [SettingSectionSpec]（携带 [Glyph]）与 [SettingDetailBridge]。
class SettingPageScrollSpyController extends ChangeNotifier {
  SettingPageScrollSpyController({
    this.pageId,
    List<SettingSectionSpec> declaredSections = const <SettingSectionSpec>[],
    this.bridge,
  }) : inner = VenireSettingPageScrollSpyController(
         pageId: pageId,
         declaredSections: declaredSections
             .map((s) => s.toVenireSpec())
             .toList(growable: false),
         bridge: bridge?.inner,
         instantTransitions: eInkInstantRoutes,
         onFocusEntry: (entryId) => settingFocusRequest.value = entryId,
       ) {
    _sections.value = List<SettingSectionSpec>.unmodifiable(declaredSections);
    inner.sections.addListener(_syncSectionsFromInner);
    inner.addListener(notifyListeners);
  }

  final String? pageId;
  final SettingDetailBridge? bridge;
  final VenireSettingPageScrollSpyController inner;

  final ValueNotifier<List<SettingSectionSpec>> _sections =
      ValueNotifier<List<SettingSectionSpec>>(const []);

  ScrollSpyController<String> get spyController => inner.spyController;
  ValueListenable<List<SettingSectionSpec>> get sections => _sections;
  ValueListenable<String?> get activeSectionId => inner.activeSectionId;
  ValueListenable<String?> get highlightedSectionId =>
      inner.highlightedSectionId;
  ValueListenable<double> get scrollProgress => inner.scrollProgress;

  List<SettingSectionSpec> get currentSections => _sections.value;
  String? get currentActiveSectionId => inner.currentActiveSectionId;

  void _syncSectionsFromInner() {
    final mapped = inner.sections.value
        .map(SettingSectionSpec.fromVenireSpec)
        .toList(growable: false);
    if (!listEquals(_sections.value, mapped)) {
      _sections.value = List<SettingSectionSpec>.unmodifiable(mapped);
      if (pageId != null && bridge != null) {
        bridge!.updateSections(pageId!, _sections.value);
      }
    }
  }

  void updateDeclaredSections(List<SettingSectionSpec> next) {
    inner.updateDeclaredSections(
      next.map((s) => s.toVenireSpec()).toList(growable: false),
    );
  }

  String? resolveAndRegisterGroup({
    String? explicitId,
    String? title,
    Glyph? icon,
  }) => inner.resolveAndRegisterGroup(
    explicitId: explicitId,
    title: title,
    iconToken: icon,
  );

  bool canClaimJump(SettingSectionJumpTarget target) =>
      inner.canClaimJump(target);

  Future<void> scrollToSection(
    String sectionId, {
    String? entryId,
    BuildContext? fallbackContext,
  }) => inner.scrollToSection(
    sectionId,
    entryId: entryId,
    fallbackContext: fallbackContext,
  );

  @override
  void dispose() {
    inner.sections.removeListener(_syncSectionsFromInner);
    inner.removeListener(notifyListeners);
    inner.dispose();
    _sections.dispose();
    super.dispose();
  }
}

/// 在 [SettingPageShell] 内部挂载的 Scroll Spy 作用域。
class SettingScrollSpyScope extends StatefulWidget {
  const SettingScrollSpyScope({
    super.key,
    required this.child,
    this.pageId,
    this.declaredSections = const <SettingSectionSpec>[],
    this.leadingInsetPx = 20.0,
  });

  final Widget child;
  final String? pageId;
  final List<SettingSectionSpec> declaredSections;
  final double leadingInsetPx;

  static SettingPageScrollSpyController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_SettingScrollSpyInherited>()
        ?.controller;
  }

  @override
  State<SettingScrollSpyScope> createState() => _SettingScrollSpyScopeState();
}

class _SettingScrollSpyScopeState extends State<SettingScrollSpyScope> {
  SettingPageScrollSpyController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final detailScope = SettingDetailScope.maybeOf(context);
    final effectivePageId = widget.pageId ?? detailScope?.pageId;
    final effectiveDeclared = widget.declaredSections.isNotEmpty
        ? widget.declaredSections
        : (detailScope?.declaredSections ?? const <SettingSectionSpec>[]);
    final bridge = detailScope?.bridge;

    if (_controller == null ||
        _controller!.pageId != effectivePageId ||
        _controller!.bridge != bridge) {
      _controller?.dispose();
      _controller = SettingPageScrollSpyController(
        pageId: effectivePageId,
        declaredSections: effectiveDeclared,
        bridge: bridge,
      );
      if (effectivePageId != null &&
          bridge != null &&
          effectiveDeclared.isNotEmpty) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          bridge.updateSections(effectivePageId, effectiveDeclared);
          bridge.updateActiveSection(
            effectivePageId,
            _controller?.currentActiveSectionId,
          );
        });
      }
    } else {
      _controller!.updateDeclaredSections(effectiveDeclared);
    }
  }

  @override
  void initState() {
    super.initState();
    settingSectionJumpRequest.addListener(_maybeClaimJump);
    SchedulerBinding.instance.addPostFrameCallback((_) => _maybeClaimJump());
  }

  @override
  void dispose() {
    settingSectionJumpRequest.removeListener(_maybeClaimJump);
    _controller?.dispose();
    super.dispose();
  }

  void _maybeClaimJump() {
    final target = settingSectionJumpRequest.value;
    final controller = _controller;
    if (target == null || controller == null || !mounted) return;
    if (!controller.canClaimJump(target)) return;

    settingSectionJumpRequest.value = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        controller.scrollToSection(
          target.sectionId,
          entryId: target.entryId,
          fallbackContext: context,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return _SettingScrollSpyInherited(
      controller: controller,
      child: ScrollSpyScope<String>(
        controller: controller.spyController,
        region: ScrollSpyRegion.readingPosition(
          anchor: ScrollSpyAnchor.pixels(widget.leadingInsetPx),
          extentPx: 180.0,
        ),
        policy: const ScrollSpyPolicy.readingPosition(pinBoundaryEdges: true),
        stability: const ScrollSpyStability(
          hysteresisPx: 20.0,
          minPrimaryDuration: Duration(milliseconds: 90),
        ),
        child: widget.child,
      ),
    );
  }
}

class _SettingScrollSpyInherited extends InheritedWidget {
  const _SettingScrollSpyInherited({
    required this.controller,
    required super.child,
  });

  final SettingPageScrollSpyController controller;

  @override
  bool updateShouldNotify(_SettingScrollSpyInherited oldWidget) =>
      oldWidget.controller != controller;
}

/// 移动端与长设置页顶部的 MD3 Expressive「吸顶可展开目录胶囊（Sticky Outline Pill）」，
/// 委托给公共包 [VenireSettingStickyOutlineBar]。
class SettingStickyOutlineBar extends StatelessWidget {
  const SettingStickyOutlineBar({
    super.key,
    required this.controller,
    this.maxWidth = 768,
    this.compact = false,
  });

  final SettingPageScrollSpyController controller;
  final double maxWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return VenireSettingStickyOutlineBar(
      controller: controller.inner,
      maxWidth: maxWidth,
      compact: compact,
      instantTransitions: eInkInstantRoutes,
      iconBuilder: _rossiGlyphIconBuilder,
    );
  }
}

/// 独立设置页内用于吸顶展示 [SettingStickyOutlineBar] 的 Sliver。
class SettingStickyOutlineSliver extends StatelessWidget {
  const SettingStickyOutlineSliver({
    super.key,
    required this.maxWidth,
    required this.backgroundColor,
  });

  final double maxWidth;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final controller = SettingScrollSpyScope.maybeOf(context);
    if (controller == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return ValueListenableBuilder<List<SettingSectionSpec>>(
      valueListenable: controller.sections,
      builder: (context, sections, _) {
        if (sections.length < 2) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverPersistentHeader(
          pinned: true,
          delegate: _RossiStickyOutlineHeaderDelegate(
            extent: 44.0,
            backgroundColor: backgroundColor,
            child: SettingStickyOutlineBar(
              controller: controller,
              maxWidth: maxWidth,
            ),
          ),
        );
      },
    );
  }
}

class _RossiStickyOutlineHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _RossiStickyOutlineHeaderDelegate({
    required this.extent,
    required this.backgroundColor,
    required this.child,
  });

  final double extent;
  final Color backgroundColor;
  final Widget child;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: backgroundColor,
      child: Align(alignment: Alignment.center, child: child),
    );
  }

  @override
  bool shouldRebuild(covariant _RossiStickyOutlineHeaderDelegate oldDelegate) =>
      oldDelegate.extent != extent ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.child != child;
}
