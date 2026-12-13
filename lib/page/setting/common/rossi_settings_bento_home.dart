import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/page/setting/common/setting_browser.dart';

/// Rossi 版 MD3E 非对称 Bento 设置侧栏首页（对齐 Ptilo `PtiloSettingsBentoHome`）：
/// - 顶部采用非对称 Hero 拼图（左 106 主题/外观大卡 + 右 94 双叠卡）；
/// - 其余分组按双列卡片与 3 列 Expressive 异形徽章方卡紧密编排，零单调长横条堆叠；
/// - 固定行高内使用 `FittedBox(fit: BoxFit.scaleDown)`，保证大字号/窄侧栏零溢出。
class RossiSettingsBentoHome extends StatelessWidget {
  const RossiSettingsBentoHome({
    super.key,
    required this.groups,
    required this.selectedId,
    required this.showSelectionHighlight,
    required this.onSelectDestination,
  });

  final List<SettingDestinationGroup> groups;
  final String? selectedId;
  final bool showSelectionHighlight;
  final ValueChanged<SettingDestination> onSelectDestination;

  bool _isSelected(SettingDestination entry) =>
      showSelectionHighlight && selectedId == entry.id;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final allEntries = groups.expand((g) => g.entries).toList(growable: false);
    if (allEntries.isEmpty) {
      return const SizedBox.shrink();
    }

    // 选出顶部 Hero 拼图（优先取前 3 项，通常是外观、提示样式、通知或阅读器）。
    final heroIds = <String>{};
    final heroEntries = allEntries.take(3).toList(growable: false);
    for (final entry in heroEntries) {
      heroIds.add(entry.id);
    }

    return ListView(
      key: const ValueKey('rossi_settings_bento_home'),
      restorationId: 'rossi_settings_bento_home_scroll',
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        if (heroEntries.length >= 3) ...[
          SizedBox(
            height: 236,
            child: Row(
              children: [
                Expanded(
                  flex: 106,
                  child: _RossiHeroBentoTile(
                    key: ValueKey('rossi_bento_tile_${heroEntries[0].id}'),
                    entry: heroEntries[0],
                    selected: _isSelected(heroEntries[0]),
                    onTap: () => onSelectDestination(heroEntries[0]),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 94,
                  child: Column(
                    children: [
                      Expanded(
                        child: _RossiCompactHeroTile(
                          key: ValueKey(
                            'rossi_bento_tile_${heroEntries[1].id}',
                          ),
                          entry: heroEntries[1],
                          shape: M3EShapeKind.sunny,
                          bg: scheme.tertiaryContainer,
                          fg: scheme.onTertiaryContainer,
                          selected: _isSelected(heroEntries[1]),
                          onTap: () => onSelectDestination(heroEntries[1]),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _RossiCompactHeroTile(
                          key: ValueKey(
                            'rossi_bento_tile_${heroEntries[2].id}',
                          ),
                          entry: heroEntries[2],
                          shape: M3EShapeKind.clover4Leaf,
                          bg: scheme.secondaryContainer,
                          fg: scheme.onSecondaryContainer,
                          selected: _isSelected(heroEntries[2]),
                          onTap: () => onSelectDestination(heroEntries[2]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        for (var gIdx = 0; gIdx < groups.length; gIdx++) ...[
          Builder(
            builder: (context) {
              final group = groups[gIdx];
              final remaining = heroEntries.length >= 3
                  ? group.entries
                        .where((e) => !heroIds.contains(e.id))
                        .toList(growable: false)
                  : group.entries;
              if (remaining.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 4, bottom: 10),
                    child: Text(
                      group.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  ..._buildGroupRows(context, remaining, gIdx),
                  const SizedBox(height: 14),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  List<Widget> _buildGroupRows(
    BuildContext context,
    List<SettingDestination> entries,
    int groupIndex,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    var i = 0;

    while (i < entries.length) {
      final remaining = entries.length - i;
      if (remaining == 1) {
        final entry = entries[i];
        rows.add(
          SizedBox(
            height: 82,
            child: _RossiWideBentoTile(
              key: ValueKey('rossi_bento_tile_${entry.id}'),
              entry: entry,
              shape: _shapeFor(groupIndex * 7 + i),
              tone: _toneFor(scheme, groupIndex + i),
              selected: _isSelected(entry),
              onTap: () => onSelectDestination(entry),
            ),
          ),
        );
        i += 1;
      } else if (remaining == 3 || (remaining >= 5 && i >= 2)) {
        final slice = entries.sublist(i, i + 3);
        rows.add(
          SizedBox(
            height: 106,
            child: Row(
              children: [
                for (var k = 0; k < slice.length; k++) ...[
                  if (k > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _RossiTrioBentoTile(
                      key: ValueKey('rossi_bento_tile_${slice[k].id}'),
                      entry: slice[k],
                      shape: _shapeFor(groupIndex * 7 + i + k),
                      tone: _toneFor(scheme, groupIndex + i + k),
                      selected: _isSelected(slice[k]),
                      onTap: () => onSelectDestination(slice[k]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
        i += 3;
      } else {
        final left = entries[i];
        final right = entries[i + 1];
        final isAsymmetric = (groupIndex + i).isEven;
        rows.add(
          SizedBox(
            height: 112,
            child: Row(
              children: [
                Expanded(
                  flex: isAsymmetric ? 108 : 96,
                  child: _RossiPairBentoTile(
                    key: ValueKey('rossi_bento_tile_${left.id}'),
                    entry: left,
                    shape: _shapeFor(groupIndex * 7 + i),
                    tone: _toneFor(scheme, groupIndex + i),
                    selected: _isSelected(left),
                    onTap: () => onSelectDestination(left),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: isAsymmetric ? 92 : 104,
                  child: _RossiPairBentoTile(
                    key: ValueKey('rossi_bento_tile_${right.id}'),
                    entry: right,
                    shape: _shapeFor(groupIndex * 7 + i + 1),
                    tone: _toneFor(scheme, groupIndex + i + 1),
                    selected: _isSelected(right),
                    onTap: () => onSelectDestination(right),
                  ),
                ),
              ],
            ),
          ),
        );
        i += 2;
      }
      if (i < entries.length) {
        rows.add(const SizedBox(height: 12));
      }
    }

    return rows;
  }

  M3EShapeKind _shapeFor(int index) {
    const shapes = <M3EShapeKind>[
      M3EShapeKind.cookie7Sided,
      M3EShapeKind.clover4Leaf,
      M3EShapeKind.softBurst,
      M3EShapeKind.sunny,
      M3EShapeKind.cookie9Sided,
      M3EShapeKind.arch,
      M3EShapeKind.flower,
    ];
    return shapes[index % shapes.length];
  }

  (Color bg, Color fg) _toneFor(ColorScheme scheme, int index) {
    return switch (index % 3) {
      0 => (scheme.primaryContainer, scheme.onPrimaryContainer),
      1 => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    };
  }
}

class _RossiBentoSurface extends StatefulWidget {
  const _RossiBentoSurface({
    required this.selected,
    required this.onTap,
    required this.child,
    this.cornerRadius = 26,
    this.pressedCornerRadius = 16,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final double cornerRadius;
  final double pressedCornerRadius;

  @override
  State<_RossiBentoSurface> createState() => _RossiBentoSurfaceState();
}

class _RossiBentoSurfaceState extends State<_RossiBentoSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(
      _pressed ? widget.pressedCornerRadius : widget.cornerRadius,
    );
    final bg = widget.selected
        ? scheme.secondaryContainer
        : scheme.surfaceContainerLowest;
    final border = widget.selected
        ? BorderSide(color: scheme.primary.withValues(alpha: 0.55), width: 1.5)
        : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.35));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: ShapeDecoration(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          onHighlightChanged: (v) {
            if (_pressed != v) setState(() => _pressed = v);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class _RossiHeroBentoTile extends StatelessWidget {
  const _RossiHeroBentoTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final SettingDestination entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _RossiBentoSurface(
      selected: selected,
      onTap: onTap,
      cornerRadius: 28,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                M3EShapeContainer(
                  kind: M3EShapeKind.cookie12Sided,
                  width: 48,
                  height: 48,
                  color: selected ? scheme.primary : scheme.primaryContainer,
                  child: Center(
                    child: GlyphIcon(
                      entry.icon,
                      size: 24,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                Row(
                  spacing: 4,
                  children: [
                    _Dot(scheme.primary),
                    _Dot(scheme.secondary),
                    _Dot(scheme.tertiary),
                  ],
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                if (entry.subtitle.isNotEmpty)
                  Text(
                    entry.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RossiCompactHeroTile extends StatelessWidget {
  const _RossiCompactHeroTile({
    super.key,
    required this.entry,
    required this.shape,
    required this.bg,
    required this.fg,
    required this.selected,
    required this.onTap,
  });

  final SettingDestination entry;
  final M3EShapeKind shape;
  final Color bg;
  final Color fg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _RossiBentoSurface(
      selected: selected,
      onTap: onTap,
      cornerRadius: 24,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                M3EShapeContainer(
                  kind: shape,
                  width: 36,
                  height: 36,
                  color: selected ? scheme.primary : bg,
                  child: Center(
                    child: GlyphIcon(
                      entry.icon,
                      size: 18,
                      color: selected ? scheme.onPrimary : fg,
                    ),
                  ),
                ),
                if (entry.detailBuilder == null)
                  GlyphIcon(
                    AppGlyphs.openInFull,
                    size: 15,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (entry.subtitle.isNotEmpty)
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RossiPairBentoTile extends StatelessWidget {
  const _RossiPairBentoTile({
    super.key,
    required this.entry,
    required this.shape,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final SettingDestination entry;
  final M3EShapeKind shape;
  final (Color bg, Color fg) tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _RossiBentoSurface(
      selected: selected,
      onTap: onTap,
      cornerRadius: 24,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                M3EShapeContainer(
                  kind: shape,
                  width: 36,
                  height: 36,
                  color: selected ? scheme.primary : tone.$1,
                  child: Center(
                    child: GlyphIcon(
                      entry.icon,
                      size: 18,
                      color: selected ? scheme.onPrimary : tone.$2,
                    ),
                  ),
                ),
                if (entry.detailBuilder == null)
                  GlyphIcon(
                    AppGlyphs.openInFull,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (entry.subtitle.isNotEmpty)
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RossiTrioBentoTile extends StatelessWidget {
  const _RossiTrioBentoTile({
    super.key,
    required this.entry,
    required this.shape,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final SettingDestination entry;
  final M3EShapeKind shape;
  final (Color bg, Color fg) tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _RossiBentoSurface(
      selected: selected,
      onTap: onTap,
      cornerRadius: 22,
      pressedCornerRadius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              M3EShapeContainer(
                kind: shape,
                width: 38,
                height: 38,
                color: selected ? scheme.primary : tone.$1,
                child: Center(
                  child: GlyphIcon(
                    entry.icon,
                    size: 18,
                    color: selected ? scheme.onPrimary : tone.$2,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: 88,
                child: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (entry.subtitle.isNotEmpty)
                SizedBox(
                  width: 88,
                  child: Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RossiWideBentoTile extends StatelessWidget {
  const _RossiWideBentoTile({
    super.key,
    required this.entry,
    required this.shape,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final SettingDestination entry;
  final M3EShapeKind shape;
  final (Color bg, Color fg) tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _RossiBentoSurface(
      selected: selected,
      onTap: onTap,
      cornerRadius: 24,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            M3EShapeContainer(
              kind: shape,
              width: 40,
              height: 40,
              color: selected ? scheme.primary : tone.$1,
              child: Center(
                child: GlyphIcon(
                  entry.icon,
                  size: 20,
                  color: selected ? scheme.onPrimary : tone.$2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (entry.subtitle.isNotEmpty)
                    Text(
                      entry.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            GlyphIcon(
              entry.detailBuilder == null
                  ? AppGlyphs.openInFull
                  : AppGlyphs.chevronForward,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
