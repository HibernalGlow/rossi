import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_toolbar_shell.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 顶栏「版式」面板。
///
/// 装的是**neo 没有对应物**的那几项本仓自有开关：双页无缝、切页动画、侧边留白、
/// 护眼滤镜、自动滚屏速度。首页独立 neo 有同名项，已经并到缩放面板里去了；
/// 单双页与阅读方向是主行的常驻按钮，这里不再重复放一份（两个入口写同一个
/// 字段是本仓明确要避免的事，见 `ReadingModeCapsule` 的注释）。
class ReaderLayoutPanel extends StatelessWidget {
  final bool soloWidePages;
  final VoidCallback? onToggleSoloWidePages;

  const ReaderLayoutPanel({
    super.key,
    this.soloWidePages = false,
    this.onToggleSoloWidePages,
  });

  @override
  Widget build(BuildContext context) {
    final readSetting = context.select(
      (GlobalSettingCubit c) => c.state.readSetting,
    );

    return ReaderToolbarPanelRow(
      children: [
        ReaderToolbarLabel(t.reader.twoPages),
        ReaderToolbarPill(
          children: [
            _Toggle(
              icon: AppGlyphs.columnsThree,
              tooltip: t.reader.removeTwoPageSeam,
              selected: readSetting.doublePageSeamless,
              onTap: () => context.read<GlobalSettingCubit>().updateReadSetting(
                (s) => s.copyWith(doublePageSeamless: !s.doublePageSeamless),
              ),
            ),
            if (onToggleSoloWidePages != null)
              _Toggle(
                icon: AppGlyphs.panorama,
                tooltip: soloWidePages ? '宽页独占：已开启' : '宽页独占：已关闭',
                selected: soloWidePages,
                onTap: onToggleSoloWidePages!,
              ),
          ],
        ),
        const ReaderToolbarSeparator(),
        const ReaderToolbarLabel('翻页'),
        ReaderToolbarPill(
          children: [
            _Toggle(
              icon: AppGlyphs.motion,
              tooltip: readSetting.noAnimation
                  ? t.reader.pageAnimationOff
                  : t.reader.pageAnimationOn,
              selected: !readSetting.noAnimation,
              onTap: () => context.read<GlobalSettingCubit>().updateReadSetting(
                (s) => s.copyWith(noAnimation: !s.noAnimation),
              ),
            ),
          ],
        ),
        const ReaderToolbarSeparator(),
        ReaderToolbarLabel(t.reader.marginWhitespace),
        ReaderToolbarPill(
          children: [
            _Toggle(
              icon: AppGlyphs.aspectRatio,
              tooltip: t.reader.readerSafeMarginBothSides,
              selected: readSetting.sidePaddingEnabled,
              onTap: () => context.read<GlobalSettingCubit>().updateReadSetting(
                (s) => s.copyWith(sidePaddingEnabled: !s.sidePaddingEnabled),
              ),
            ),
            const _SidePaddingStepper(),
          ],
        ),
        const ReaderToolbarSeparator(),
        const ReaderToolbarLabel('滤镜'),
        ReaderToolbarPill(
          children: [
            _Toggle(
              icon: AppGlyphs.eye,
              tooltip: t.reader.toggleReaderFilter,
              selected: readSetting.readFilterEnabled,
              onTap: () => context.read<GlobalSettingCubit>().updateReadSetting(
                (s) => s.copyWith(readFilterEnabled: !s.readFilterEnabled),
              ),
            ),
          ],
        ),
        const ReaderToolbarSeparator(),
        ReaderToolbarLabel(t.reader.autoScroll),
        _AutoScrollSpeedControl(readSetting: readSetting),
      ],
    );
  }
}

/// 面板里的一颗图标开关（与主行那颗同一份几何与状态层，
/// 只是语义上是「开/关」而非「展开」）。
class _Toggle extends StatelessWidget {
  final Glyph icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _Toggle({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ReaderToolbarIconButton(
      icon: icon,
      tooltip: tooltip,
      selected: selected,
      onPressed: onTap,
    );
  }
}

/// 侧边留白的百分比微调（0~30，一次 2 个点）。
class _SidePaddingStepper extends StatelessWidget {
  const _SidePaddingStepper();

  @override
  Widget build(BuildContext context) {
    final percent = context.select(
      (GlobalSettingCubit c) => c.state.readSetting.sidePaddingPercent,
    );
    final enabled = context.select(
      (GlobalSettingCubit c) => c.state.readSetting.sidePaddingEnabled,
    );
    return _Stepper(
      label: '$percent%',
      enabled: enabled,
      onDecrement: () => context.read<GlobalSettingCubit>().updateReadSetting(
        (s) => s.copyWith(
          sidePaddingPercent: (s.sidePaddingPercent - 2).clamp(0, 30),
        ),
      ),
      onIncrement: () => context.read<GlobalSettingCubit>().updateReadSetting(
        (s) => s.copyWith(
          sidePaddingPercent: (s.sidePaddingPercent + 2).clamp(0, 30),
        ),
      ),
    );
  }
}

/// 自动滚屏速度：条漫按列距、横翻按页间隔，各自一套上下限。
class _AutoScrollSpeedControl extends StatelessWidget {
  final ReadSettingState readSetting;

  const _AutoScrollSpeedControl({required this.readSetting});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isColumn = readSetting.readMode == 0;
    final intervalMs = isColumn
        ? readSetting.autoScrollColumnIntervalMs
        : readSetting.autoScrollPageIntervalMs;

    return ReaderToolbarPill(
      emphasized: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            t.reader.intervalSeconds(
              seconds: (intervalMs / 1000).toStringAsFixed(1),
            ),
            style: theme.textTheme.labelSmall,
          ),
        ),
        _Stepper(
          label: '',
          enabled: true,
          onDecrement: () =>
              context.read<GlobalSettingCubit>().updateReadSetting((s) {
                if (isColumn) {
                  return s.copyWith(
                    autoScrollColumnIntervalMs:
                        (s.autoScrollColumnIntervalMs + 200).clamp(400, 5000),
                  );
                }
                return s.copyWith(
                  autoScrollPageIntervalMs: (s.autoScrollPageIntervalMs + 500)
                      .clamp(1000, 10000),
                );
              }),
          onIncrement: () =>
              context.read<GlobalSettingCubit>().updateReadSetting((s) {
                if (isColumn) {
                  return s.copyWith(
                    autoScrollColumnIntervalMs:
                        (s.autoScrollColumnIntervalMs - 200).clamp(400, 5000),
                  );
                }
                return s.copyWith(
                  autoScrollPageIntervalMs: (s.autoScrollPageIntervalMs - 500)
                      .clamp(1000, 10000),
                );
              }),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _Stepper({
    required this.label,
    required this.enabled,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tint = enabled
        ? colorScheme.onSurfaceVariant
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.38);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(color: tint),
            ),
          ),
        _stepButton(AppGlyphs.remove, enabled ? onDecrement : null, tint),
        _stepButton(AppGlyphs.add, enabled ? onIncrement : null, tint),
      ],
    );
  }

  static Widget _stepButton(Glyph icon, VoidCallback? onTap, Color color) =>
      InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: GlyphIcon(icon, size: 15, color: color),
        ),
      );
}
