import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/venire_design_system.dart' show VenireDivider;

/// 双语台词栏布局形态（ADR-0025 Phase 2.1）。
///
/// 不依赖 LaMa 擦字、不改底图一个像素，因此与无损原图及 AI 超分 100% 共存：
/// - [sidebar]：桌面右侧本页台词栏，逐条展示编号 + 原文 + 译文；
/// - [bottomBar]：窄屏/移动端底部大字条，逐条切换当前气泡译文。
enum BilingualPanelLayout { sidebar, bottomBar }

class BilingualDialoguePanel extends StatefulWidget {
  const BilingualDialoguePanel({
    required this.layer,
    this.layout = BilingualPanelLayout.sidebar,
    this.selectedIndex = 0,
    this.onSelectBox,
    this.onClose,
    super.key,
  });

  final TranslatedPageLayer layer;
  final BilingualPanelLayout layout;
  final int selectedIndex;
  final ValueChanged<int>? onSelectBox;
  final VoidCallback? onClose;

  @override
  State<BilingualDialoguePanel> createState() => _BilingualDialoguePanelState();
}

class _BilingualDialoguePanelState extends State<BilingualDialoguePanel> {
  bool _showSource = true;
  late int _activeIndex;

  @override
  void initState() {
    super.initState();
    _activeIndex = _clampIndex(widget.selectedIndex);
  }

  @override
  void didUpdateWidget(BilingualDialoguePanel old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex ||
        old.layer != widget.layer) {
      _activeIndex = _clampIndex(widget.selectedIndex);
    }
  }

  int _clampIndex(int idx) {
    if (widget.layer.boxes.isEmpty) return 0;
    return idx.clamp(0, widget.layer.boxes.length - 1);
  }

  void _select(int idx) {
    final clamped = _clampIndex(idx);
    setState(() => _activeIndex = clamped);
    widget.onSelectBox?.call(clamped);
  }

  Future<void> _copyBox(TranslatedBox box) async {
    final content = _showSource && box.source.isNotEmpty
        ? '${box.source}\n${box.text}'
        : box.text;
    await Clipboard.setData(ClipboardData(text: content));
    if (mounted) showSuccessToast('已复制台词');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.layer.boxes.isEmpty) {
      return const SizedBox.shrink();
    }
    return switch (widget.layout) {
      BilingualPanelLayout.sidebar => _buildSidebar(context),
      BilingualPanelLayout.bottomBar => _buildBottomBar(context),
    };
  }

  Widget _buildSidebar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      elevation: 2,
      child: SizedBox(
        width: 300,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
              child: Row(
                children: [
                  const GlyphIcon(AppGlyphs.translate, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '本页台词（${widget.layer.boxes.length}）',
                      style: theme.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _showSource = !_showSource),
                    child: Text(_showSource ? '隐藏原文' : '显示原文'),
                  ),
                  if (widget.onClose != null)
                    IconButton(
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                      onPressed: widget.onClose,
                    ),
                ],
              ),
            ),
            const VenireDivider(height: 1),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: widget.layer.boxes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final box = widget.layer.boxes[index];
                  final selected = index == _activeIndex;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _select(index),
                    onLongPress: () => _copyBox(box),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.secondaryContainer.withValues(alpha: 0.65)
                            : colors.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? colors.primary
                              : colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '#${index + 1}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (box.truncated) ...[
                                const SizedBox(width: 6),
                                Text(
                                  '识别截断',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.error,
                                  ),
                                ),
                              ],
                              const Spacer(),
                              InkWell(
                                onTap: () => _copyBox(box),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: GlyphIcon(AppGlyphs.copy, size: 14),
                                ),
                              ),
                            ],
                          ),
                          if (_showSource && box.source.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            SelectableText(
                              box.source,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          SelectableText(
                            box.text.isEmpty ? '（无译文）' : box.text,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final boxes = widget.layer.boxes;
    final box = boxes[_activeIndex];
    return Material(
      color: colors.surfaceContainerHigh.withValues(alpha: 0.94),
      elevation: 4,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${_activeIndex + 1} / ${boxes.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (box.truncated) ...[
                  const SizedBox(width: 8),
                  Text(
                    '识别截断',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _showSource = !_showSource),
                  child: Text(_showSource ? '隐藏原文' : '显示原文'),
                ),
                IconButton(
                  icon: const GlyphIcon(AppGlyphs.chevronBack, size: 18),
                  onPressed: _activeIndex > 0
                      ? () => _select(_activeIndex - 1)
                      : null,
                ),
                IconButton(
                  icon: const GlyphIcon(AppGlyphs.chevronForward, size: 18),
                  onPressed: _activeIndex + 1 < boxes.length
                      ? () => _select(_activeIndex + 1)
                      : null,
                ),
                if (widget.onClose != null)
                  IconButton(
                    icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
            if (_showSource && box.source.isNotEmpty) ...[
              Text(
                box.source,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              box.text.isEmpty ? '（无译文）' : box.text,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}
