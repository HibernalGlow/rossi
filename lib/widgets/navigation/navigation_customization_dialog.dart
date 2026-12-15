// 「自定义导航栏」弹窗：委托至 `venire_design_system` 的统一
// `VenireNavigationCustomizationDialog`，支持桌面侧栏 / 移动端 Dock 双页签、
// 主区 + 底部快捷区拖拽排序、层叠图标开关与每项随机系统形状配置。

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/navigation/navigation_entries.dart';
import 'package:zephyr/widgets/navigation/rossi_navigation_visual_prefs.dart';

/// 一支布局的草稿：**主区** + **底部快捷区**。
class NavigationLayoutDraft {
  const NavigationLayoutDraft({required this.main, required this.actions});

  /// 主区（侧栏上半 / Dock 胶囊）。页面与动作都能放。
  final List<NavigationEntryId> main;

  /// 底部快捷区（侧栏底部 / Dock 尾部溢出菜单）。**只放动作**。
  final List<NavigationEntryId> actions;

  NavigationLayoutDraft copyWith({
    List<NavigationEntryId>? main,
    List<NavigationEntryId>? actions,
  }) => NavigationLayoutDraft(
    main: main ?? this.main,
    actions: actions ?? this.actions,
  );
}

/// 打开统一导航自定义弹窗。
Future<void> showCustomNavigationDialog(
  BuildContext context, {
  required NavigationLayoutDraft desktop,
  required NavigationLayoutDraft mobile,
  required List<NavigationEntryId> availableItems,
  required void Function(
    NavigationLayoutDraft desktop,
    NavigationLayoutDraft mobile,
  )
  onChanged,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => CustomNavigationDialog(
      desktop: desktop,
      mobile: mobile,
      availableItems: availableItems,
      onChanged: onChanged,
    ),
  );
}

/// 从设置里那份持久化形状直接开弹窗。
Future<void> showCustomNavigationDialogFor(
  BuildContext context, {
  required List<String> storedDesktopPageIds,
  required List<String>? storedDesktopActionIds,
  required List<String> storedMobilePageIds,
  required List<String>? storedMobileActionIds,
  required void Function(
    NavigationLayoutDraft desktop,
    NavigationLayoutDraft mobile,
  )
  onChanged,
}) {
  final allowed = availableNavigationEntries();
  final mainFallback = defaultNavigationEntries();
  final actionFallback = defaultNavigationActions(allowed);

  NavigationLayoutDraft draft(List<String> main, List<String>? actions) {
    final mainItems = resolveNavigationEntryIds(
      stored: main,
      allowed: allowed,
      fallback: mainFallback,
    );
    final actionItems = resolveNavigationActionIds(
      stored: actions,
      allowed: allowed,
      fallback: actionFallback,
    );
    return NavigationLayoutDraft(
      main: mainItems,
      actions: [
        for (final id in actionItems)
          if (!mainItems.contains(id)) id,
      ],
    );
  }

  return showCustomNavigationDialog(
    context,
    desktop: draft(storedDesktopPageIds, storedDesktopActionIds),
    mobile: draft(storedMobilePageIds, storedMobileActionIds),
    availableItems: allowed,
    onChanged: onChanged,
  );
}

class CustomNavigationDialog extends StatelessWidget {
  const CustomNavigationDialog({
    super.key,
    required this.desktop,
    required this.mobile,
    required this.availableItems,
    required this.onChanged,
  });

  final NavigationLayoutDraft desktop;
  final NavigationLayoutDraft mobile;
  final List<NavigationEntryId> availableItems;
  final void Function(
    NavigationLayoutDraft desktop,
    NavigationLayoutDraft mobile,
  )
  onChanged;

  static NavigationLayoutDraft _toRossiDraft(
    VenireNavigationLayoutDraft draft,
    List<NavigationEntryId> availableItems,
  ) {
    final byName = {for (final id in availableItems) id.name: id};
    return NavigationLayoutDraft(
      main: [
        for (final raw in draft.main)
          if (byName[raw] != null) byName[raw]!,
      ],
      actions: [
        for (final raw in draft.actions)
          if (byName[raw] != null) byName[raw]!,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final visualPrefs = RossiNavigationVisualPrefs.instance;
    final defaultMain = defaultNavigationEntries()
        .where(availableItems.contains)
        .map((e) => e.name)
        .toList(growable: false);
    final defaultActions = defaultNavigationActions(availableItems)
        .map((e) => e.name)
        .toList(growable: false);

    final specs = <VenireNavigationEntrySpec>[
      for (final id in availableItems)
        VenireNavigationEntrySpec(
          id: id.name,
          label: id.label,
          icon: GlyphIcon(id.glyph, size: 20),
          selectedIcon: GlyphIcon(id.glyph, size: 20, fill: 1.0),
          kind: id.isAction
              ? VenireNavigationEntryKind.action
              : VenireNavigationEntryKind.page,
          energyFamily: energyFamilyForRossiEntry(id),
          defaultLayers: visualPrefs.defaultLayersFor(id),
        ),
    ];

    final desktopDraft = VenireNavigationLayoutDraft(
      main: [for (final id in desktop.main) id.name],
      actions: [for (final id in desktop.actions) id.name],
      layeredIcons: visualPrefs.layeredIcons,
      layers: visualPrefs.customLayers,
    );
    final mobileDraft = VenireNavigationLayoutDraft(
      main: [for (final id in mobile.main) id.name],
      actions: [for (final id in mobile.actions) id.name],
      layeredIcons: visualPrefs.layeredIcons,
      layers: visualPrefs.customLayers,
    );
    final defaultDraft = VenireNavigationLayoutDraft(
      main: defaultMain,
      actions: defaultActions,
      layeredIcons: true,
    );

    return VenirePrismThemeBridge(
      child: VenireNavigationCustomizationDialog(
        availableEntries: specs,
        desktop: desktopDraft,
        mobile: mobileDraft,
        defaultDesktop: defaultDraft,
        defaultMobile: defaultDraft,
        minMainPages: kMinNavigationPageCount,
        showActionsSection: true,
        labels: VenireNavigationCustomizationLabels(
          title: t.navigation.customizeTitle,
          hint: t.navigation.customizeHint,
          desktopTab: t.navigation.customizeDesktopTab,
          mobileTab: t.navigation.customizeMobileTab,
          mainSection: t.navigation.customizeMainSection,
          actionsSection: t.navigation.customizeActionsSection,
          actionsHint: t.navigation.customizeActionsHint,
          available: t.navigation.customizeAvailable,
          actionTag: t.navigation.customizeActionTag,
          moveToActions: t.navigation.customizeMoveToActions,
          moveToMain: t.navigation.customizeMoveToMain,
          hide: t.navigation.customizeHide,
          reset: t.navigation.customizeReset,
          cancel: t.common.cancel,
          save: t.navigation.customizeDone,
          saveFailed: t.navigation.customizeDone,
          done: t.navigation.customizeDone,
        ),
        onChanged: (nextDesktop, nextMobile) {
          visualPrefs.updateFromDraft(
            layeredIcons: nextDesktop.layeredIcons,
            layers: nextDesktop.layers,
          );
          onChanged(
            _toRossiDraft(nextDesktop, availableItems),
            _toRossiDraft(nextMobile ?? nextDesktop, availableItems),
          );
        },
      ),
    );
  }
}
