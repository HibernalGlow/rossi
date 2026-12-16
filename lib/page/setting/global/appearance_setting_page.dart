import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireCheckbox, VenireSlider;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/i18n/system_locale_service.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/font_setting/view/font_setting_page.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/page/setting/common/setting_route.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart'
    hide
        clampNarrowNavigationWidth,
        kDefaultNarrowNavigationWidth,
        kMaxNarrowNavigationWidth,
        kMinNarrowNavigationWidth;
import 'package:zephyr/page/setting/global/widgets.dart';
import 'package:zephyr/page/setting/global/widgets/app_icon_setting_section.dart';
import 'package:zephyr/page/setting/global/widgets/appearance_theme_picker.dart';
import 'package:zephyr/page/setting/global/widgets/expressive_theme_studio_section.dart';
import 'package:zephyr/page/theme_color/theme_color.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/motion/motion_level.dart';
import 'package:zephyr/widgets/navigation/navigation_customization_dialog.dart';
import 'package:zephyr/widgets/navigation/navigation_entries.dart';
import 'package:zephyr/widgets/navigation/navigation_layout.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/workspace/model/workspace_startup.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

// 「导航栏」那一段：两个壳的开关、窄屏自动切与阈值、自定义导航入口。
part 'parts/appearance_navigation_part.dart';

/// 桌面三平台。自制标题栏只在这三个平台上有（见 `main.dart` 里
/// `DesktopShellFrame` 的挂载条件），所以这一项也只在这三个平台上出现 ——
/// 手机上摆一颗按了没反应的开关比不摆更糟。
bool get _isDesktopPlatform =>
    !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

@RoutePage()
class AppearanceSettingPage extends StatelessWidget {
  const AppearanceSettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<GlobalSettingCubit>();
    final state = cubit.state;

    return SettingPageShell(
      title: t.settings.appearance,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          SettingGroup(
            title: t.settings.theme,
            icon: AppGlyphs.palette,
            children: [
              AppearanceThemePicker(
                value: state.themeMode,
                seedColor: state.seedColor,
                onChanged: (value) => cubit.updateState(
                  (current) => current.copyWith(themeMode: value),
                ),
              ),
              if (!isOhos) _dynamicColor(context, state, cubit),
              // 以前只在关掉动态取色时才给这一项（种子色在动态色下没意义）。
              // 现在这页还承载「导入 tweakcn 主题」，而导入的 token 是**覆盖**在
              // 动态色 / fromSeed 之上的，两者可以共存 —— 入口不该再被动态色挡掉。
              changeThemeColor(context),
              _comicReadTopContainer(state, cubit),
              _isAMOLED(state, cubit),
              _showPluginHome(state, cubit),
              _showPluginCloudFavorite(state, cubit),
              _showSearchBookmark(state, cubit),
              _showScrollbar(state, cubit),
              if (state.effectiveShowScrollbar)
                _alwaysShowScrollbar(state, cubit),
            ],
          ),
          // 系统图标（启动器 / Dock）与应用内图标两条独立线，置于外观页靠前位置便于直接切换。
          const AppIconSettingSection(),
          SettingGroup(
            title: t.settings.motionAndShapes,
            icon: AppGlyphs.motion,
            children: [
              _motionLevelTile(context, state, cubit),
              _expressiveShapeStyleTile(context, state, cubit),
            ],
          ),
          // 双主题切换（默认 MD3 Expressive / 可选 CalmUI 原版）+ 预设/色板/对比度/35 形状工作室。
          const ExpressiveThemeStudioSection(),
          // 导入保留独立表单分组，避免在主题分组里再次套容器。
          const TweakcnImportCard(),
          SettingGroup(
            title: t.settings.language,
            icon: AppGlyphs.translate,
            children: [
              _languageTile(context, state, cubit),
              _fontSettings(context),
            ],
          ),
          if (_isDesktopPlatform)
            SettingGroup(
              title: t.settings.windowGroup,
              icon: AppGlyphs.devices,
              children: [
                // 桌面专属：那一条 40px 的自制标题栏改成透明浮层。
                if (_isDesktopPlatform)
                  _transparentDesktopTitleBar(state, cubit),
                // 摆放方式只在开关打开时才需要回答 —— 关着时摆出来只会让人犹豫。
                if (_isDesktopPlatform && state.transparentDesktopTitleBar)
                  _transparentTitleBarMode(state, cubit),
              ],
            ),
          // 导航栏那一段摆在「外观」这一屏：它和主题、标题栏一样是
          // 「应用外壳长什么样」，而不是工作台内部的事。
          SettingGroup(
            title: t.navigation.navigationChrome,
            icon: AppGlyphs.layoutTabs,
            children: navigationChromeTiles(
              context: context,
              state: state,
              cubit: cubit,
            ).skip(1).toList(),
          ),
          SettingGroup(
            title: t.discover.title,
            icon: AppGlyphs.compass,
            children: [
              SettingGroup.switchTile(
                leading: const GlyphIcon(AppGlyphs.book),
                title: Text(t.discover.tabCoverMode),
                subtitle: Text(t.discover.tabCoverModeDesc),
                value: state.discoverSetting.tabCoverMode,
                onChanged: (value) => cubit.updateDiscoverSetting(
                  (current) => current.copyWith(tabCoverMode: value),
                ),
              ),
            ],
          ),
          // 上游详情布局 / 漫画详情页设置 / 章节倒序统一归入书架与内容分组。
          SettingGroup(
            title: t.settings.bookshelf,
            icon: AppGlyphs.columnsThree,
            children: [
              SettingGroup.switchTile(
                leading: const GlyphIcon(AppGlyphs.columnsThree),
                title: Text(t.settings.detailLayout),
                subtitle: Text(t.settings.detailLayoutSubtitle),
                value: state.bookshelfSetting.detailLayout,
                onChanged: (value) {
                  cubit.updateBookshelfSetting(
                    (current) => current.copyWith(detailLayout: value),
                  );
                  showSuccessToast(t.common.settingSaved);
                },
              ),
              _comicDetail(context),
              SettingGroup.switchTile(
                leading: const GlyphIcon(AppGlyphs.sort),
                title: Text(t.settings.reverseChapters),
                subtitle: Text(t.settings.reverseChaptersSubtitle),
                value: state.bookshelfSetting.reverseChapters,
                onChanged: (value) {
                  cubit.updateBookshelfSetting(
                    (current) => current.copyWith(reverseChapters: value),
                  );
                  showSuccessToast(t.common.settingSaved);
                },
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _motionLevelTile(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkOverrides = state.eInkSetting.shouldRemoveRouteTransition;
    final effective = einkOverrides ? MotionLevel.off : state.motionLevel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ExpressiveShapeBadge(
                icon: AppGlyphs.motion,
                seed: 17,
                role: ExpressiveShapeRole.iconBadge,
                size: 36,
                tone: ExpressiveTone.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '动效等级',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      einkOverrides
                          ? '当前已由墨水屏模式强制关闭全部动效'
                          : effective.description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ExpressiveSegmentedOptionBar<MotionLevel>(
            values: MotionLevel.values,
            selected: effective,
            labelOf: (level) => level.label,
            disabled: einkOverrides,
            onSelected: (level) {
              if (state.motionLevel == level) return;
              cubit.updateState(
                (current) => current.copyWith(motionLevel: level),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _expressiveShapeStyleTile(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ExpressiveShapeBadge(
                icon: AppGlyphs.sparkle,
                seed: 31,
                role: ExpressiveShapeRole.iconBadge,
                size: 36,
                tone: ExpressiveTone.tertiary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Expressive 形状风格',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.expressiveShapeStyle.description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ExpressiveSegmentedOptionBar<ExpressiveShapeStyle>(
            values: ExpressiveShapeStyle.values,
            selected: state.expressiveShapeStyle,
            labelOf: (style) => style.label,
            onSelected: (style) {
              if (state.expressiveShapeStyle == style) return;
              cubit.updateState(
                (current) => current.copyWith(expressiveShapeStyle: style),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _languageTile(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    final labels = {
      null: t.settings.followSystemLanguage,
      for (final appLocale in AppLocale.values)
        I18nHelper.toFlutterLocale(appLocale): I18nHelper.displayName(
          appLocale,
        ),
    };

    final currentValue = state.localeFollowsSystem ? null : state.locale;
    final currentLabel = labels[currentValue]!;

    return ListTile(
      leading: const GlyphIcon(AppGlyphs.translate),
      title: Text(t.settings.language),
      subtitle: Text(t.settings.languageSubtitle),
      trailing: FluentDropdown<Locale?>(
        value: currentValue,
        displayValue: currentLabel,
        items: labels,
        onChanged: (value) async {
          if (value == currentValue) return;
          if (value == null) {
            final systemInfo = await SystemLocaleService.getInfo();
            await cubit.setSystemLocale(systemInfo.locale);
          } else {
            await cubit.setLocale(value, followsSystem: false);
          }
          if (context.mounted) {
            showInfoToast(t.settings.languageChangedRestartHint);
          }
        },
      ),
    );
  }

  Widget _dynamicColor(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    final bridge = VenireWorkspaceScope.maybeOf(context);
    final effectiveValue = bridge?.useDynamicColor ?? state.dynamicColor;
    return SettingGroup.switchTile(
      leading: const GlyphIcon(AppGlyphs.palette),
      title: Text(t.settings.dynamicColor),
      subtitle: Text(t.settings.dynamicColorSubtitle),
      value: effectiveValue,
      onChanged: (bool value) {
        cubit.updateState((current) => current.copyWith(dynamicColor: value));
        bridge?.onSetUseDynamicColor?.call(value);
      },
    );
  }

  Widget _fontSettings(BuildContext context) {
    return ListTile(
      leading: const GlyphIcon(AppGlyphs.textSize),
      title: Text(t.settings.fontSettings),
      subtitle: Text(t.settings.fontSettingsSubtitle),
      trailing: const GlyphIcon(AppGlyphs.chevronForward),
      onTap: () {
        Navigator.of(context).push(
          settingPageRoute(
            context: context,
            builder: (_) => const FontSettingPage(),
          ),
        );
      },
    );
  }

  Widget _isAMOLED(GlobalSettingState state, GlobalSettingCubit cubit) {
    return SettingGroup.switchTile(
      leading: const GlyphIcon(AppGlyphs.contrast),
      title: Text(t.settings.amoled),
      subtitle: Text(t.settings.amoledSubtitle),
      value: state.isAMOLED,
      onChanged: (bool value) {
        cubit.updateState((current) => current.copyWith(isAMOLED: value));
      },
    );
  }

  /// 桌面端自制标题栏：开 = 不占位、浮在内容上（透明）；关 = 原来的实色一行。
  Widget _transparentDesktopTitleBar(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    return SettingGroup.switchTile(
      leading: const GlyphIcon(AppGlyphs.openExternal),
      title: Text(t.settings.transparentDesktopTitleBar),
      subtitle: Text(t.settings.transparentDesktopTitleBarSubtitle),
      value: state.transparentDesktopTitleBar,
      onChanged: (bool value) {
        cubit.updateState(
          (current) => current.copyWith(transparentDesktopTitleBar: value),
        );
      },
    );
  }

  /// 透明档的摆放方式：独立行（默认）/ 融合浮层。缩进挂在开关下面，
  /// 归属关系一眼可见；两个 Radio 共享同一个 groupValue。
  Widget _transparentTitleBarMode(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    void select(bool fused) {
      cubit.updateState(
        (current) => current.copyWith(transparentTitleBarFused: fused),
      );
    }

    // RadioGroup 管组值与回调（3.35 起 RadioListTile 自带的两个参数已废弃）。
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Column(
        children: [
          ListTile(
            leading: VenireCheckbox(
              isCircle: true,
              value: !state.transparentTitleBarFused,
              onChanged: (_) => select(false),
            ),
            title: Text(t.settings.transparentTitleBarRow),
            subtitle: Text(t.settings.transparentTitleBarRowSubtitle),
            onTap: () => select(false),
          ),
          ListTile(
            leading: VenireCheckbox(
              isCircle: true,
              value: state.transparentTitleBarFused,
              onChanged: (_) => select(true),
            ),
            title: Text(t.settings.transparentTitleBarOverlay),
            subtitle: Text(t.settings.transparentTitleBarOverlaySubtitle),
            onTap: () => select(true),
          ),
        ],
      ),
    );
  }

  Widget _comicReadTopContainer(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    return SettingGroup.switchTile(
      leading: const GlyphIcon(AppGlyphs.devices),
      title: Text(t.settings.notchAdaptation),
      subtitle: Text(t.settings.notchAdaptationSubtitle),
      value: state.readSetting.comicReadTopContainer,
      onChanged: (bool value) {
        cubit.updateReadSetting(
          (current) => current.copyWith(comicReadTopContainer: value),
        );
      },
    );
  }

  Widget _comicDetail(BuildContext context) {
    return ListTile(
      leading: const GlyphIcon(AppGlyphs.book),
      title: Text(t.settings.comicDetail),
      subtitle: Text(t.settings.comicDetailSubtitle),
      trailing: const GlyphIcon(AppGlyphs.chevronForward),
      onTap: () => context.pushRoute(const ComicDetailSettingRoute()),
    );
  }

  Widget _showPluginHome(GlobalSettingState state, GlobalSettingCubit cubit) =>
      SettingGroup.switchTile(
        leading: const GlyphIcon(AppGlyphs.home),
        title: Text(t.settings.showPluginHome),
        subtitle: Text(t.settings.showPluginHomeSubtitle),
        value: state.showPluginHome,
        onChanged: (value) => cubit.updateState(
          (current) => current.copyWith(showPluginHome: value),
        ),
      );

  Widget _showPluginCloudFavorite(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) => SettingGroup.switchTile(
    leading: const GlyphIcon(AppGlyphs.cloud),
    title: Text(t.settings.showPluginCloudFavorite),
    subtitle: Text(t.settings.showPluginCloudFavoriteSubtitle),
    value: state.showPluginCloudFavorite,
    onChanged: (value) => cubit.updateState(
      (current) => current.copyWith(showPluginCloudFavorite: value),
    ),
  );

  Widget _showSearchBookmark(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) => SettingGroup.switchTile(
    leading: const GlyphIcon(AppGlyphs.bookmark),
    title: Text(t.settings.showSearchBookmark),
    subtitle: Text(t.settings.showSearchBookmarkSubtitle),
    value: state.showSearchBookmark,
    onChanged: (value) => cubit.updateState(
      (current) => current.copyWith(showSearchBookmark: value),
    ),
  );

  Widget _showScrollbar(GlobalSettingState state, GlobalSettingCubit cubit) =>
      SettingGroup.switchTile(
        leading: const GlyphIcon(AppGlyphs.sort),
        title: Text(t.settings.showScrollbar),
        subtitle: Text(t.settings.showScrollbarSubtitle),
        value: state.effectiveShowScrollbar,
        onChanged: (value) => cubit.updateState(
          (current) => current.copyWith(showScrollbar: value),
        ),
      );

  Widget _alwaysShowScrollbar(
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) => SettingGroup.switchTile(
    leading: const GlyphIcon(AppGlyphs.pin),
    title: Text(t.settings.alwaysShowScrollbar),
    subtitle: Text(t.settings.alwaysShowScrollbarSubtitle),
    value: state.alwaysShowScrollbar,
    onChanged: (value) => cubit.updateState(
      (current) => current.copyWith(alwaysShowScrollbar: value),
    ),
  );
}

/// MD3 Expressive 连接式分段胶囊选项条：
/// 首尾外角 20dp，中间衔接内角 6dp，选中项形变为完整胶囊并切至 primaryContainer。
class _ExpressiveSegmentedOptionBar<T> extends StatelessWidget {
  const _ExpressiveSegmentedOptionBar({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.disabled = false,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final bool disabled;

  BorderRadius _radiusFor(int index, int count, bool isSelected) {
    if (isSelected || count <= 1) {
      return BorderRadius.circular(999);
    }
    const outer = Radius.circular(ExpressiveShapeTokens.large);
    const inner = Radius.circular(ExpressiveShapeTokens.extraSmall);
    if (index == 0) {
      return const BorderRadius.only(
        topLeft: outer,
        bottomLeft: outer,
        topRight: inner,
        bottomRight: inner,
      );
    }
    if (index == count - 1) {
      return const BorderRadius.only(
        topLeft: inner,
        bottomLeft: inner,
        topRight: outer,
        bottomRight: outer,
      );
    }
    return ExpressiveShapeTokens.radiusXs;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < values.length * 108;
        final items = [
          for (final (index, item) in values.indexed)
            _buildSegment(
              context,
              theme: theme,
              scheme: scheme,
              item: item,
              radius: compact
                  ? BorderRadius.circular(item == selected ? 999 : 14)
                  : _radiusFor(index, values.length, item == selected),
              expand: !compact,
            ),
        ];
        if (compact) {
          return Wrap(spacing: 6, runSpacing: 6, children: items);
        }
        return Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(child: items[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required ThemeData theme,
    required ColorScheme scheme,
    required T item,
    required BorderRadius radius,
    required bool expand,
  }) {
    final isSelected = item == selected;
    final bg = disabled
        ? scheme.surfaceContainerHighest.withValues(alpha: 0.45)
        : isSelected
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;
    final fg = disabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : isSelected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: !disabled,
      label: labelOf(item),
      child: AnimatedContainer(
        duration: ExpressiveMotion.duration(
          context,
          ExpressiveMotion.spatialDuration,
        ),
        curve: ExpressiveMotion.spatialCurveOf(context),
        decoration: BoxDecoration(color: bg, borderRadius: radius),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: disabled ? null : () => onSelected(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSelected) ...[
                    GlyphIcon(AppGlyphs.check, size: 15, color: fg),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      labelOf(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: fg,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
