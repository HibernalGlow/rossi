import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_status_chip.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_disclosure.dart';
import 'package:zephyr/page/comic_read/widgets/settings/sections/super_resolution_section.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/widgets/real_sr_model_management_section.dart';

/// 阅读器非模态侧边超分拓展面板（宽屏搭配 `VenireNonModalSideDrawer`，窄屏搭配 `VenireAdaptiveSheet`）。
///
/// 顶部提供会话级临时「允许强制超分」开关，下方原地复用 [SuperResolutionSection]
///（本书模式、本书开关、原图对比、全局自动超分、分辨率阈值、引擎/模型/预超分/日志、条件超分）。
class RossiReaderSuperResolutionDrawer extends StatelessWidget {
  const RossiReaderSuperResolutionDrawer({super.key, required this.onClose});

  final VoidCallback onClose;

  Future<void> _toggleForceUpscale(BuildContext context, bool next) async {
    if (next && !await ensureSuperResolutionModel(context)) return;
    if (!context.mounted) return;
    RealSrForceUpscale.instance.setEnabled(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final animate = !MediaQuery.disableAnimationsOf(context);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
            child: Row(
              children: [
                GlyphIcon(AppGlyphs.sparkle, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.reader.upscaleQuickDrawerTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose,
                  icon: const GlyphIcon(AppGlyphs.close, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: SettingsPresentationScope(
              showDescriptions: true,
              animate: animate,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                children: [
                  ListenableBuilder(
                    listenable: RealSrForceUpscale.instance,
                    builder: (context, _) {
                      final enabled = RealSrForceUpscale.instance.enabled;
                      return Container(
                        key: const ValueKey('reader-drawer-force-upscale-card'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: enabled
                              ? scheme.tertiaryContainer.withValues(alpha: 0.52)
                              : scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.65,
                                ),
                          borderRadius: BorderRadius.circular(16),
                          border: enabled
                              ? Border.all(
                                  color: scheme.tertiary.withValues(
                                    alpha: 0.45,
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            GlyphIcon(
                              AppGlyphs.bolt,
                              size: 17,
                              color: enabled
                                  ? scheme.tertiary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          t.reader.forceUpscale,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: enabled
                                              ? scheme.tertiaryContainer
                                              : scheme.surfaceContainerHigh,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          t.reader.temporaryTag,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: enabled
                                                    ? scheme.onTertiaryContainer
                                                    : scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    t.reader.forceUpscaleSubtitle,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            M3ESwitch(
                              key: const ValueKey(
                                'reader-drawer-force-upscale-switch',
                              ),
                              selectedIcon: const GlyphIcon(
                                AppGlyphs.check,
                                size: 16,
                              ),
                              value: enabled,
                              onChanged: (next) =>
                                  unawaited(_toggleForceUpscale(context, next)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  const SuperResolutionSection(showTitle: false),
                  if (!hasSuperResolutionEngineChoice)
                    const RealSrModelManagementSection(grouped: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
