import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/src/rust/api/file_manager/tags.dart';
import 'package:zephyr/src/rust/api/file_manager/types.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/workspace/widgets/library_view/library_tag_text.dart';

typedef FileTagChange = ({String raw, bool add});

Future<FileTagChange?> showFileManagerTagEditor(
  BuildContext context,
  FileManagerEntry entry,
) => showPopupPanel<FileTagChange>(
  context: context,
  presentation: PopupPresentation.modal,
  builder: (_) => FileManagerTagEditor(entry: entry),
);

enum FileTagGroup {
  artist('作者 / 社团'),
  parody('原作 / 同人'),
  character('角色'),
  meta('语言 / 活动'),
  content('属性'),
  general('通用'),
  other('其他');

  const FileTagGroup(this.label);
  final String label;

  static FileTagGroup of(String raw) {
    final lower = raw.toLowerCase();
    if (lower.startsWith('artist:') ||
        lower.startsWith('eh:artist:') ||
        lower.startsWith('group:') ||
        lower.startsWith('eh:group:') ||
        lower.startsWith('ai-artist:')) {
      return FileTagGroup.artist;
    }
    if (lower.startsWith('copyright:') ||
        lower.startsWith('eh:parody:') ||
        lower.startsWith('parody:')) {
      return FileTagGroup.parody;
    }
    if (lower.startsWith('character:') || lower.startsWith('eh:character:')) {
      return FileTagGroup.character;
    }
    if (lower.startsWith('ed:lang:') ||
        lower.startsWith('eh:language:') ||
        lower.startsWith('eh:reclass:') ||
        lower.startsWith('eh:event:')) {
      return FileTagGroup.meta;
    }
    if (lower.startsWith('eh:female:') ||
        lower.startsWith('eh:male:') ||
        lower.startsWith('eh:mixed:') ||
        lower.startsWith('eh:other:')) {
      return FileTagGroup.content;
    }
    if (lower.startsWith('general:')) {
      return FileTagGroup.general;
    }
    return FileTagGroup.other;
  }

  /// 在有命名空间前缀但未命中词典时，剥去展示冗余前缀仅保留本体；已翻译则原样展示。
  static String compactLabel(FileManagerTag tag) {
    if (tag.text != tag.raw) return tag.text;
    final idx = tag.raw.lastIndexOf(':');
    if (idx <= 0 || idx + 1 >= tag.raw.length) return tag.text;
    return tag.raw.substring(idx + 1).replaceAll('_', ' ');
  }

  static String compactShort(FileManagerTag tag) {
    if (tag.short != tag.raw) return tag.short;
    final idx = tag.raw.lastIndexOf(':');
    if (idx <= 0 || idx + 1 >= tag.raw.length) return tag.short;
    return tag.raw.substring(idx + 1).replaceAll('_', ' ');
  }
}

class FileManagerTagChips extends StatefulWidget {
  const FileManagerTagChips({
    super.key,
    required this.tags,
    this.onRemove,
    this.onTap,
    this.onExclude,
    this.activeTags = const {},
    this.excludedTags = const {},
    this.grouped = false,
    this.collapseThreshold,
  });

  final List<FileManagerTag> tags;
  final ValueChanged<String>? onRemove;
  final ValueChanged<String>? onTap;
  final ValueChanged<String>? onExclude;
  final Set<String> activeTags;
  final Set<String> excludedTags;
  final bool grouped;
  final int? collapseThreshold;

  @override
  State<FileManagerTagChips> createState() => _FileManagerTagChipsState();
}

class _FileManagerTagChipsState extends State<FileManagerTagChips> {
  bool _expanded = false;
  String _filter = '';
  final _filterController = TextEditingController();

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  (Color bg, Color fg) _toneFor(ColorScheme scheme, FileTagGroup group) {
    return switch (group) {
      FileTagGroup.artist => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      FileTagGroup.parody => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      FileTagGroup.character => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      FileTagGroup.meta => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
      FileTagGroup.content || FileTagGroup.general || FileTagGroup.other => (
        scheme.surfaceContainerHigh,
        scheme.onSurface,
      ),
    };
  }

  Widget _buildChip(BuildContext context, FileManagerTag tag, bool stripNs) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final group = FileTagGroup.of(tag.raw);
    final key = tag.raw.toLowerCase();
    final active = widget.activeTags.contains(key);
    final excluded = widget.excludedTags.contains(key);
    final (groupBg, groupFg) = _toneFor(scheme, group);
    final bg = excluded
        ? scheme.errorContainer
        : active
        ? scheme.primary
        : groupBg;
    final fg = excluded
        ? scheme.onErrorContainer
        : active
        ? scheme.onPrimary
        : groupFg;
    final style = theme.textTheme.labelMedium!.copyWith(color: fg);
    final displayText = stripNs ? FileTagGroup.compactLabel(tag) : tag.text;
    final displayShort = stripNs ? FileTagGroup.compactShort(tag) : tag.short;
    final tooltipParts = <String>[
      tag.raw,
      if (!tag.inSidecar) t.settings.fileTagReadOnly,
      if (widget.onTap != null && widget.onExclude != null)
        '点击筛选 · 右键排除'
      else if (widget.onTap != null)
        '点击筛选',
    ];
    Widget chip = InputChip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: bg,
      selectedColor: bg,
      selected: active || excluded,
      showCheckmark: false,
      side: BorderSide(
        color: excluded
            ? scheme.error.withValues(alpha: 0.45)
            : active
            ? scheme.primary
            : scheme.outlineVariant.withValues(alpha: 0.35),
      ),
      label: LibraryTagText(
        text: excluded ? '-$displayText' : displayText,
        short: excluded ? '-$displayShort' : displayShort,
        style: style,
      ),
      onPressed: widget.onTap != null ? () => widget.onTap!(tag.raw) : null,
      deleteButtonTooltipMessage: t.common.remove,
      onDeleted: tag.inSidecar && widget.onRemove != null
          ? () => widget.onRemove!(tag.raw)
          : null,
    );
    if (widget.onExclude != null) {
      chip = GestureDetector(
        onSecondaryTap: () => widget.onExclude!(tag.raw),
        child: chip,
      );
    }
    return Tooltip(message: tooltipParts.join(' · '), child: chip);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final threshold = widget.collapseThreshold;
    final canCollapse = threshold != null && widget.tags.length > threshold;
    final query = _filter.trim().toLowerCase();
    final visible = query.isEmpty
        ? (canCollapse && !_expanded
              ? widget.tags.take(threshold).toList()
              : widget.tags)
        : widget.tags
              .where(
                (t) =>
                    t.raw.toLowerCase().contains(query) ||
                    t.text.toLowerCase().contains(query) ||
                    t.short.toLowerCase().contains(query),
              )
              .toList();

    final hasNamespaces =
        widget.grouped && widget.tags.any((t) => t.raw.contains(':'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_expanded && widget.tags.length > 24) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              height: 34,
              child: TextField(
                controller: _filterController,
                style: theme.textTheme.bodySmall,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  hintText: '在 ${widget.tags.length} 个标签中筛选…',
                  suffixIcon: _filter.isEmpty
                      ? null
                      : IconButton(
                          iconSize: 16,
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            _filterController.clear();
                            setState(() => _filter = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
          ),
        ],
        if (visible.isEmpty)
          Text(
            '没有匹配的标签',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        else if (!hasNamespaces)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final tag in visible) _buildChip(context, tag, false),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final group in FileTagGroup.values)
                if (visible.any((t) => FileTagGroup.of(t.raw) == group)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Text(
                      group.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final tag in visible)
                        if (FileTagGroup.of(tag.raw) == group)
                          _buildChip(context, tag, true),
                    ],
                  ),
                ],
            ],
          ),
        if (canCollapse) ...[
          const SizedBox(height: 8),
          ActionChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            label: Text(
              _expanded
                  ? '收起标签'
                  : '展开全部 ${widget.tags.length} 个标签',
              style: theme.textTheme.labelSmall,
            ),
            onPressed: () => setState(() {
              _expanded = !_expanded;
              if (!_expanded && _filter.isNotEmpty) {
                _filterController.clear();
                _filter = '';
              }
            }),
          ),
        ],
      ],
    );
  }
}

class FileManagerTagEditor extends StatefulWidget {
  const FileManagerTagEditor({
    super.key,
    required this.entry,
    this.resolve = fileManagerResolveTag,
  });
  final FileManagerEntry entry;
  final Future<List<String>> Function({required String input}) resolve;
  @override
  State<FileManagerTagEditor> createState() => _FileManagerTagEditorState();
}

class _FileManagerTagEditorState extends State<FileManagerTagEditor> {
  Timer? _debounce;
  int _serial = 0;
  List<String> _choices = const [];
  FileTagChange? _change;
  Object? _error;
  final _input = TextEditingController();

  @override
  void dispose() {
    _serial++;
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _lookup(String value) {
    final serial = ++_serial;
    _debounce?.cancel();
    setState(() {
      _choices = const [];
      _change = null;
      _error = null;
    });
    if (value.trim().isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 140), () async {
      try {
        final choices = await widget.resolve(input: value.trim());
        if (!mounted || serial != _serial) return;
        setState(() {
          _choices = choices;
          if (choices.length == 1) _change = (raw: choices.single, add: true);
        });
      } catch (error) {
        if (mounted && serial == _serial) setState(() => _error = error);
      }
    });
  }

  void _remove(String raw) {
    _input.clear();
    _lookup('');
    setState(() => _change = (raw: raw, add: false));
  }

  @override
  Widget build(BuildContext context) {
    final change = _change;
    return PopupPanel(
      title: Text(t.settings.fileTagEdit),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.entry.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            FileManagerTagChips(
              tags: widget.entry.tags ?? const [],
              onRemove: _remove,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _input,
              autofocus: true,
              decoration: InputDecoration(
                labelText: t.settings.fileTagInput,
                errorText: _error?.toString(),
              ),
              onChanged: _lookup,
            ),
            if (_choices.length > 1) ...[
              const SizedBox(height: 8),
              Text(t.settings.fileTagChoose),
              Wrap(
                spacing: 6,
                children: [
                  for (final raw in _choices)
                    ChoiceChip(
                      label: Text(raw),
                      selected: change?.raw == raw,
                      onSelected: (_) =>
                          setState(() => _change = (raw: raw, add: true)),
                    ),
                ],
              ),
            ],
            if (change != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '${change.add ? t.settings.fileTagAdd : t.common.remove} · ${change.raw}',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.common.cancel),
        ),
        FilledButton(
          onPressed: change == null
              ? null
              : () => Navigator.of(context).pop(change),
          child: Text(t.common.save),
        ),
      ],
    );
  }
}
