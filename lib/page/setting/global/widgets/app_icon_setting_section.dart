import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show ConnectedButtonGroup, ConnectedButtonOption, ConnectedButtonSize;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/widgets/toast.dart';

/// 「应用图标」设置段：系统图标（启动器 / Dock）与应用内图标两条独立线。
///
/// - 系统图标走原生桥接（macOS `NSApp.applicationIconImage`、Android
///   `activity-alias`），平台不支持或作为 Venire 模块嵌入时只展示说明文字；
/// - 应用内图标只影响 `BrandAppIcon` 的矢量绘制，立即生效。
///
/// 两条线都只消费宿主 `ColorScheme`，不写死品牌色，因此预览与实际渲染一致。
class AppIconSettingSection extends StatelessWidget {
  const AppIconSettingSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppIconController.instance,
      builder: (context, _) {
        final controller = AppIconController.instance;
        return SettingGroup(
          title: t.settings.appIconGroup,
          icon: AppGlyphs.apps,
          children: [
            _SystemIconTile(controller: controller),
            _InternalIconTile(controller: controller),
          ],
        );
      },
    );
  }
}

class _SystemIconTile extends StatelessWidget {
  const _SystemIconTile({required this.controller});

  final AppIconController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subtitle = controller.embeddedInVenire
        ? t.settings.appIconSystemEmbedded
        : controller.systemIconSupported
        ? t.settings.appIconSystemSubtitle
        : t.settings.appIconSystemUnsupported;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.settings.appIconSystem,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (controller.canChangeSystemIcon) ...[
            const SizedBox(height: 12),
            ConnectedButtonGroup.singleSelect<RossiAppIconStyle>(
              equalWidth: true,
              size: ConnectedButtonSize.m,
              selected: controller.systemIcon,
              options: [
                for (final style in RossiAppIconStyle.values)
                  ConnectedButtonOption<RossiAppIconStyle>(
                    value: style,
                    label: Text(_styleLabel(style)),
                    icon: BrandAppIcon(size: 20, styleOverride: style),
                    enabled: !controller.isUpdatingSystemIcon,
                  ),
              ],
              onChanged: (style) => _apply(context, style),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _apply(BuildContext context, RossiAppIconStyle style) async {
    if (style == controller.systemIcon) return;
    HapticFeedback.selectionClick();
    final result = await controller.setSystemIcon(style);
    if (result.applied) return;
    final message = result.message;
    if (message == null || message.isEmpty) return;
    if (!context.mounted) return;
    showErrorToast(t.settings.appIconApplyFailed(message: message));
  }
}

class _InternalIconTile extends StatelessWidget {
  const _InternalIconTile({required this.controller});

  final AppIconController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.settings.appIconInternal,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            t.settings.appIconInternalSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          ConnectedButtonGroup.singleSelect<RossiInternalIconMode>(
            equalWidth: true,
            size: ConnectedButtonSize.m,
            selected: controller.internalIconMode,
            options: [
              ConnectedButtonOption<RossiInternalIconMode>(
                value: RossiInternalIconMode.followSystem,
                label: Text(t.settings.appIconFollowSystem),
              ),
              for (final style in RossiAppIconStyle.values)
                ConnectedButtonOption<RossiInternalIconMode>(
                  value: _modeOf(style),
                  label: Text(_styleLabel(style)),
                  icon: BrandAppIcon(size: 20, styleOverride: style),
                ),
            ],
            onChanged: (mode) {
              if (mode == controller.internalIconMode) return;
              HapticFeedback.selectionClick();
              controller.setInternalIconMode(mode);
            },
          ),
        ],
      ),
    );
  }
}

RossiInternalIconMode _modeOf(RossiAppIconStyle style) => switch (style) {
  RossiAppIconStyle.wolf => RossiInternalIconMode.wolf,
  RossiAppIconStyle.expressive => RossiInternalIconMode.expressive,
};

String _styleLabel(RossiAppIconStyle style) => switch (style) {
  RossiAppIconStyle.wolf => t.settings.appIconWolf,
  RossiAppIconStyle.expressive => t.settings.appIconExpressive,
};
