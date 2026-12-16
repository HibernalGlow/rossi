import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart' show buildEmbeddedRossiReaderWidget;
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/page/setting/operation_binding/operation_binding_setting_page.dart';
import 'package:zephyr/page/setting/ptilo_reader_settings_transfer.dart';

import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireMotion, VenireSurfaceCard;

/// 供 Venire 宿主壳（如 Ptilo「阅读器与操作」设置页）原地嵌入的 Rossi 阅读器 Expressive 委派卡：
/// - 取消旧式垂直 SwitchListTile 与 ChoiceChip 表单堆叠；
/// - 提供微缩可视化阅读模式、背景色点与紧凑开关胶囊，并直接调起 Rossi 原版完整阅读器设置抽屉与键位绑定页。
class EmbeddedReaderSettingsPanel extends StatelessWidget {
  const EmbeddedReaderSettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final globalCubit = context.read<GlobalSettingCubit>();
    final state = context.watch<GlobalSettingCubit>().state;
    final read = state.readSetting;
    final opBinding = state.operationBindingSetting;
    final labels = context.t.embeddedReader;

    return VenireSurfaceCard(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: GlyphIcon(
                    AppGlyphs.openBook,
                    fill: 1.0,
                    size: 16,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        labels.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '直连 Rossi 原版阅读器设置与键位绑定',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mode in [
                  (0, labels.webtoon),
                  (1, labels.leftToRight),
                  (2, labels.rightToLeft),
                ])
                  _RossiVisualModeTile(
                    mode: mode.$1,
                    label: mode.$2,
                    selected: read.readMode == mode.$1,
                    onTap: () => globalCubit.updateReadSetting(
                      (current) => current.copyWith(readMode: mode.$1),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final bg in [
                  (ReaderBackgroundMode.auto, labels.themeBackground, scheme.surfaceContainerHighest),
                  (ReaderBackgroundMode.black, labels.black, const Color(0xFF0E0E10)),
                  (ReaderBackgroundMode.white, labels.white, const Color(0xFFF6F6F6)),
                  (ReaderBackgroundMode.grey, labels.grey, const Color(0xFF45474B)),
                  (ReaderBackgroundMode.adaptive, labels.adaptive, scheme.tertiaryContainer),
                ])
                  _RossiBgSwatchChip(
                    label: bg.$2,
                    swatch: bg.$3,
                    selected: read.readerBackgroundMode == bg.$1,
                    onTap: () => globalCubit.updateReadSetting(
                      (current) =>
                          current.copyWith(readerBackgroundMode: bg.$1),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _RossiCompactTogglePill(
                  label: labels.doublePage,
                  selected: read.doublePageMode,
                  onTap: () => globalCubit.updateReadSetting(
                    (c) => c.copyWith(doublePageMode: !c.doublePageMode),
                  ),
                ),
                _RossiCompactTogglePill(
                  label: labels.trim,
                  selected: read.autoTrimPageMargins,
                  onTap: () => globalCubit.updateReadSetting(
                    (c) =>
                        c.copyWith(autoTrimPageMargins: !c.autoTrimPageMargins),
                  ),
                ),
                _RossiCompactTogglePill(
                  label: labels.volumeKeys,
                  selected: read.volumeKeyPageTurn,
                  onTap: () => globalCubit.updateReadSetting(
                    (c) => c.copyWith(volumeKeyPageTurn: !c.volumeKeyPageTurn),
                  ),
                ),
                _RossiCompactTogglePill(
                  label: labels.enableBindings,
                  selected: opBinding.bindingsRuntime,
                  onTap: () => globalCubit.updateOperationBindingSetting(
                    (c) => c.copyWith(bindingsRuntime: !c.bindingsRuntime),
                  ),
                ),
              ],
            ),
            if (globalCubit is EmbeddedReaderSettingsCubit) ...[
              const SizedBox(height: 6),
              PtiloReaderSettingsTransfer(profile: globalCubit),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey(
                    'rossi_embedded_open_full_reader_settings',
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => showReaderSettingsSheet(context),
                  icon: const GlyphIcon(AppGlyphs.sliders, size: 16),
                  label: Text(labels.fullSettings),
                ),
                FilledButton.icon(
                  key: const ValueKey('rossi_embedded_open_operation_binding'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            buildEmbeddedRossiReaderWidget(
                              const OperationBindingSettingPage(),
                              readerSettings: globalCubit,
                            ) ??
                            BlocProvider<GlobalSettingCubit>.value(
                              value: globalCubit,
                              child: const OperationBindingSettingPage(),
                            ),
                      ),
                    );
                  },
                  icon: const GlyphIcon(AppGlyphs.keyboard, size: 16),
                  label: Text(labels.editBindings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RossiVisualModeTile extends StatelessWidget {
  const _RossiVisualModeTile({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final accent = scheme.primary;
    final radius = selected ? 13.0 : 9.0;

    final Widget glyph = Container(
      width: 22,
      height: 18,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: selected ? accent : scheme.outlineVariant,
          width: selected ? 1.3 : 0.9,
        ),
      ),
      child: switch (mode) {
        0 => Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.72 : 0.35),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
              const SizedBox(height: 1.5),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.42 : 0.2),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ],
          ),
        1 => Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.78 : 0.4),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
              const SizedBox(width: 1.5),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.36 : 0.18),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ],
          ),
        _ => Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.36 : 0.18),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
              const SizedBox(width: 1.5),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.78 : 0.4),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ],
          ),
      },
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: AnimatedContainer(
          duration: VenireMotion.defaultEffects,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.20)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.50),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.82)
                  : scheme.outlineVariant.withValues(alpha: 0.42),
              width: selected ? 1.35 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              const SizedBox(width: 6),
              Text(
                label,
                style: tt.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RossiBgSwatchChip extends StatelessWidget {
  const _RossiBgSwatchChip({
    required this.label,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: VenireMotion.defaultEffects,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.18)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(selected ? 12 : 999),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.78)
                  : scheme.outlineVariant.withValues(alpha: 0.42),
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.outline.withValues(alpha: 0.55),
                    width: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: tt.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RossiCompactTogglePill extends StatelessWidget {
  const _RossiCompactTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(selected ? 12 : 999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: VenireMotion.defaultEffects,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
          decoration: BoxDecoration(
            color: selected
                ? scheme.secondary.withValues(alpha: 0.20)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(selected ? 12 : 999),
            border: Border.all(
              color: selected
                  ? scheme.secondary.withValues(alpha: 0.75)
                  : scheme.outlineVariant.withValues(alpha: 0.42),
              width: selected ? 1.25 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: tt.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 4),
                GlyphIcon(AppGlyphs.check, size: 12, color: scheme.secondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
