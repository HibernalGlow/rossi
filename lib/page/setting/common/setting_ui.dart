import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scroll_spy/scroll_spy.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/rossi_settings_control_stage.dart';
import 'package:zephyr/page/setting/common/setting_detail_scope.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/page/setting/common/setting_scroll_spy.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';

import 'package:venire_design_system/icons.dart';
// 设置页普遍复用 CalmUI / Venire 组件，统一从这里连带导出，避免每个子页重复 import。
export 'package:venire_design_system/venire_design_system.dart';

const EdgeInsets kSettingPagePadding = EdgeInsets.fromLTRB(16, 12, 16, 24);

/// 保留旧常量名以免影响调用方；CalmUI 的 [CalmSwitch] 不再使用系统 thumb 图标。
const WidgetStateProperty<Widget> kSettingSwitchThumbIcon =
    WidgetStateProperty<Widget>.fromMap(<WidgetStatesConstraint, Widget>{
      WidgetState.selected: GlyphIcon(AppGlyphs.check),
      WidgetState.any: GlyphIcon(AppGlyphs.close),
    });

/// 兼容渲染 Rossi [Glyph] 与上游 [IconData] 两类图标。
Widget _renderCompatIcon(Object icon, {required double size, Color? color}) {
  if (icon is Glyph) {
    return GlyphIcon(icon, size: size, color: color);
  }
  if (icon is IconData) {
    return VenireAutoGlyphIcon.fromIconData(icon, size: size, color: color);
  }
  return SizedBox(width: size, height: size);
}

/// 设置页统一外壳：
/// - 默认 MD3 Expressive 主题：可折叠大标题 + 居中限宽内容区 + 页内 Scroll Spy 与吸顶目录胶囊；
/// - 可选 CalmUI 原版主题：轻盈 [CalmAppBar] + 居中限宽内容区（仍兼容双栏嵌入式右栏）。
class SettingPageShell extends StatelessWidget {
  const SettingPageShell({
    super.key,
    required this.title,
    required this.child,
    this.maxWidth = 768,
    double? maxContentWidth,
    this.actions,
    this.description,
    this.subtitle,
    this.badge,
    this.collapsingTitle = true,
    this.pageId,
    this.sections = const <SettingSectionSpec>[],
  }) : _maxContentWidth = maxContentWidth;

  final String title;
  final Widget child;
  final double maxWidth;
  final double? _maxContentWidth;
  final List<Widget>? actions;
  final String? description;
  final String? subtitle;
  final String? badge;
  final String? pageId;
  final List<SettingSectionSpec> sections;

  /// 折叠大标题是给**二级**页面的规矩（进入这一页先看清「这是哪一项、干什么用」）。
  /// 设置总入口是一级页，它下面已经有双栏浏览器自己的总览卡，再挂一个大标题就是
  /// 两遍强调 —— 那里传 false。
  final bool collapsingTitle;

  double get _effectiveMaxWidth => _maxContentWidth ?? maxWidth;

  Widget _content(ThemeData theme) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: _effectiveMaxWidth),
      child: ListTileTheme(
        data: ListTileThemeData(
          minTileHeight: 64,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 4,
          ),
          titleTextStyle: theme.textTheme.titleMedium,
          subtitleTextStyle: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          iconColor: theme.colorScheme.primary,
        ),
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final embedded = SettingDetailScope.isEmbedded(context);
    if (ExpressiveThemeController.instance.isCalmTheme) {
      return CalmPageScaffold(
        title: title,
        subtitle: subtitle ?? description,
        badge: badge,
        actions: actions ?? const <Widget>[],
        maxContentWidth: _effectiveMaxWidth,
        body: child,
      );
    }

    final theme = Theme.of(context);
    final effectiveDescription = description ?? subtitle;

    if (!collapsingTitle) {
      return Scaffold(
        backgroundColor: embedded
            ? theme.colorScheme.surface
            : theme.colorScheme.surfaceContainerLowest,
        appBar: AppBar(
          automaticallyImplyLeading: !embedded,
          backgroundColor: embedded
              ? theme.colorScheme.surface
              : theme.colorScheme.surfaceContainerLowest,
          toolbarHeight: 72,
          title: Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: actions,
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(top: false, child: _content(theme)),
      );
    }

    if (embedded) {
      final detailScope = SettingDetailScope.maybeOf(context);
      final isModernStage = detailScope?.isModernStage ?? false;
      final resolvedPageId = pageId ?? detailScope?.pageId ?? title;

      if (isModernStage) {
        final extracted = RossiSettingsAutoStageExtractor.extract(
          resolvedPageId,
          child,
        );
        if (extracted != null) {
          final livePreview = buildRossiLivePreviewForPage(
            context,
            pageId: resolvedPageId,
            panels: extracted.panels,
          );
          return Scaffold(
            backgroundColor: theme.colorScheme.surface,
            appBar: AppBar(
              automaticallyImplyLeading: false,
              leading: detailScope?.onCompactBack == null
                  ? null
                  : IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: detailScope!.onCompactBack,
                      icon: const GlyphIcon(AppGlyphs.arrowBack),
                    ),
              backgroundColor: theme.colorScheme.surface,
              toolbarHeight: 68,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (effectiveDescription != null &&
                      effectiveDescription.isNotEmpty)
                    Text(
                      effectiveDescription,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              actions: actions,
              centerTitle: false,
              scrolledUnderElevation: 0,
            ),
            body: SafeArea(
              top: false,
              child: ListTileTheme(
                data: ListTileThemeData(
                  minTileHeight: 60,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  titleTextStyle: theme.textTheme.titleMedium,
                  subtitleTextStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  iconColor: theme.colorScheme.primary,
                ),
                child: SingleChildScrollView(
                  key: ValueKey('rossi_modern_stage_scroll_$resolvedPageId'),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 64),
                  child: RossiSettingsControlStage(
                    name: resolvedPageId,
                    panels: extracted.panels,
                    preview: livePreview,
                    trailingWidgets: extracted.trailing,
                  ),
                ),
              ),
            ),
          );
        }
      }

      return SettingScrollSpyScope(
        pageId: pageId,
        declaredSections: sections,
        leadingInsetPx: 24.0,
        child: Builder(
          builder: (innerContext) {
            final spyController = SettingScrollSpyScope.maybeOf(innerContext);
            return Scaffold(
              backgroundColor: theme.colorScheme.surface,
              appBar: AppBar(
                automaticallyImplyLeading: false,
                leading: detailScope?.onCompactBack == null
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onPressed: detailScope!.onCompactBack,
                        icon: const GlyphIcon(AppGlyphs.arrowBack),
                      ),
                backgroundColor: theme.colorScheme.surface,
                toolbarHeight: 72,
                title: Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                actions: [
                  if (spyController != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Center(
                        child: SettingStickyOutlineBar(
                          controller: spyController,
                          compact: true,
                        ),
                      ),
                    ),
                  ...?actions,
                ],
                centerTitle: false,
                scrolledUnderElevation: 0,
              ),
              body: SafeArea(top: false, child: _content(theme)),
            );
          },
        ),
      );
    }

    final pageBackground = theme.colorScheme.surfaceContainerLowest;
    return SettingScrollSpyScope(
      pageId: pageId,
      declaredSections: sections,
      leadingInsetPx: 128.0,
      child: Scaffold(
        backgroundColor: pageBackground,
        body: NestedScrollView(
          headerSliverBuilder: (headerContext, innerBoxIsScrolled) => [
            M3EAppBar.sliver(
              leading: const BackButton(),
              title: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
              ),
              variant: M3EAppBarVariant.largeFlexible,
              pinned: true,
              backgroundColor: pageBackground,
              actions: actions,
            ),
            if (effectiveDescription != null && effectiveDescription.isNotEmpty)
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: _effectiveMaxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Text(
                        effectiveDescription,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            SettingStickyOutlineSliver(
              maxWidth: _effectiveMaxWidth,
              backgroundColor: pageBackground,
            ),
          ],
          body: SafeArea(top: false, child: _content(theme)),
        ),
      ),
    );
  }
}

/// 设置行左侧 30×30 圆角图标底（accentSoft + accent），供各设置页直接复用。
Widget settingTileIcon(Object icon) {
  return Builder(
    builder: (context) {
      final c = context.calm;
      final m = context.calmMetrics;
      final boxSize = m.isMobile ? 36.0 : 30.0;
      return Container(
        width: boxSize,
        height: boxSize,
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(m.isMobile ? 11 : 9),
        ),
        alignment: Alignment.center,
        child: _renderCompatIcon(
          icon,
          size: m.isMobile ? 20 : 16,
          color: c.accent,
        ),
      );
    },
  );
}

/// 设置分组标题：同时兼容 [Glyph] 与 [IconData]，并自动适配双主题。
Widget settingSectionTitle(
  BuildContext context,
  String title, {
  Object? icon,
  String? sectionId,
}) {
  if (ExpressiveThemeController.instance.isCalmTheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: CalmSectionHeader(title: title),
    );
  }
  final spyScope = SettingScrollSpyScope.maybeOf(context);
  final resolvedId = spyScope?.resolveAndRegisterGroup(
    explicitId: sectionId,
    title: title,
    icon: icon is Glyph ? icon : null,
  );
  final header = Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
    child: Row(
      children: [
        if (icon != null) ...[
          _renderCompatIcon(
            icon,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    ),
  );
  if (resolvedId == null || spyScope == null) {
    return header;
  }
  return ScrollSpyItem<String>(
    key: ValueKey<String>('setting-spy-title:$resolvedId'),
    id: resolvedId,
    child: header,
  );
}

/// 设置分类入口行：同时兼容 [Glyph] 与 [IconData]，按当前主题自动渲染。
Widget settingCategoryTile({
  required Object icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
  Widget? trailing,
}) {
  return Builder(
    builder: (context) {
      if (ExpressiveThemeController.instance.isCalmTheme) {
        final c = context.calm;
        final m = context.calmMetrics;
        return CalmListTile(
          title: title,
          subtitle: subtitle,
          onTap: onTap,
          leading: settingTileIcon(icon),
          trailing:
              trailing ??
              GlyphIcon(AppGlyphs.chevronForward, size: m.isMobile ? 20 : 18, color: c.text3),
        );
      }
      return ListTile(
        leading: _renderCompatIcon(icon, size: 22),
        title: Text(title),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: trailing ?? const GlyphIcon(AppGlyphs.chevronForward),
        onTap: onTap,
      );
    },
  );
}

/// 把若干设置行包进一张零内边距 [CalmCard]，行间用柔和细分割线。
Widget settingCardGroup(
  List<Widget> children, {
  double dividerIndent = 12,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
}) {
  final rows = <Widget>[];
  for (var i = 0; i < children.length; i++) {
    rows.add(children[i]);
    if (i != children.length - 1) {
      rows.add(
        Padding(
          padding: EdgeInsets.symmetric(horizontal: dividerIndent),
          child: const CalmDivider(),
        ),
      );
    }
  }
  return CalmCard(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    ),
  );
}

/// 设置分组卡片：
/// - 默认 Expressive 主题：走 Rossi [SettingGroup]；
/// - CalmUI 原版主题：走分组头 + [CalmCard] + [CalmDivider]。
class SettingSectionCard extends StatelessWidget {
  const SettingSectionCard({
    super.key,
    this.sectionId,
    this.title,
    this.icon,
    required this.children,
    this.subtitle,
    this.dividerIndent = 12,
  });

  final String? sectionId;

  /// 不给标题就是一张「无标题分组」：页面大标题已经说过这件事的，不必再报一遍。
  final String? title;
  final Object? icon;
  final String? subtitle;
  final double dividerIndent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (ExpressiveThemeController.instance.isCalmTheme) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null && title!.isNotEmpty)
            settingSectionTitle(context, title!, icon: icon),
          settingCardGroup(children, dividerIndent: dividerIndent),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
              child: Text(
                subtitle!,
                style: TextStyle(
                  fontSize: context.calmMetrics.caption,
                  color: context.calm.text3,
                ),
              ),
            ),
        ],
      );
    }
    return SettingGroup(
      sectionId: sectionId,
      title: title,
      icon: icon is Glyph ? icon as Glyph : null,
      children: children,
    );
  }
}

/// 设置页开关行：整行可点即切换，右侧统一 [CalmSwitch]。
Widget settingSwitchTile({
  required String title,
  required bool value,
  required ValueChanged<bool>? onChanged,
  String? subtitle,
  Object? icon,
}) {
  return CalmListTile(
    title: title,
    subtitle: subtitle,
    onTap: onChanged == null ? null : () => onChanged(!value),
    leading: icon == null ? null : settingTileIcon(icon),
    trailing: CalmSwitch(value: value, onChanged: onChanged),
  );
}

/// 设置页通用动作行（可选尾部任意控件，默认右箭头）。
Widget settingActionTile({
  required String title,
  VoidCallback? onTap,
  String? subtitle,
  Object? icon,
  Widget? trailing,
}) {
  return Builder(
    builder: (context) {
      final c = context.calm;
      final m = context.calmMetrics;
      return CalmListTile(
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        leading: icon == null ? null : settingTileIcon(icon),
        trailing:
            trailing ??
            (onTap == null
                ? null
                : GlyphIcon(AppGlyphs.chevronForward, size: m.isMobile ? 20 : 18, color: c.text3)),
      );
    },
  );
}

/// 危险操作按钮样式：在 Expressive 下采用全圆角 StadiumBorder，在 CalmUI 下取 danger 语义色。
ButtonStyle settingDangerButtonStyle(BuildContext context) {
  if (ExpressiveThemeController.instance.isCalmTheme) {
    final c = context.calm;
    return FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      backgroundColor: c.dangerSoft,
      foregroundColor: c.danger,
    );
  }
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(48),
    shape: const StadiumBorder(),
    backgroundColor: scheme.errorContainer,
    foregroundColor: scheme.onErrorContainer,
  );
}
