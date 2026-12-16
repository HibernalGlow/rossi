import 'package:zephyr/widgets/calm_panel_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_list/scene_filter/plugin_choice_dropdown.dart';
import 'package:zephyr/page/comic_list/scene_filter/plugin_list_filter_schema.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 插件列表筛选面板的返回值：包含筛选选中项与可选的跳页页码。
class PluginListFilterResult {
  const PluginListFilterResult({required this.selections, this.jumpPage});

  final Map<String, String> selections;
  final int? jumpPage;
}

/// 插件列表筛选面板（CalmUI）。
///
/// 通过 [PluginListFilterDialog.show] 打开，手机贴底，平板与桌面居中。
class PluginListFilterDialog extends StatefulWidget {
  const PluginListFilterDialog({
    super.key,
    required this.scheme,
    required this.initialSelections,
    this.currentPage = 1,
    this.showPageJump = true,
    this.isBottomSheet = false,
  });

  final bool isBottomSheet;
  final PluginListFilterSchema scheme;
  final Map<String, String> initialSelections;
  final int currentPage;
  final bool showPageJump;

  static Future<PluginListFilterResult?> show(
    BuildContext context, {
    required PluginListFilterSchema scheme,
    required Map<String, String> initialSelections,
    int currentPage = 1,
    bool showPageJump = true,
  }) {
    return showCalmPanelDialog<PluginListFilterResult>(
      context: context,
      maxWidth: 440,
      builder: (_, isBottomSheet) => PluginListFilterDialog(
        isBottomSheet: isBottomSheet,
        scheme: scheme,
        initialSelections: initialSelections,
        currentPage: currentPage,
        showPageJump: showPageJump,
      ),
    );
  }

  @override
  State<PluginListFilterDialog> createState() => _PluginListFilterDialogState();
}

class _PluginListFilterDialogState extends State<PluginListFilterDialog> {
  late final Map<String, String> _selections;
  final TextEditingController _pageController = TextEditingController();
  String? _pageError;

  @override
  void initState() {
    super.initState();
    _selections = Map<String, String>.from(widget.initialSelections);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int get _activeCount =>
      _selections.values.where((value) => value.trim().isNotEmpty).length;

  bool get _hasVisibleSchemaFields {
    for (final field in widget.scheme.fields) {
      if (field.isDropdownField) {
        return true;
      }
      final visibleLevels = field.buildVisibleLevels(_selections[field.key]);
      if (!(visibleLevels.length == 1 &&
          visibleLevels.first.options.length <= 1)) {
        return true;
      }
    }
    return false;
  }

  void _onPageChanged(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits != value) {
      _pageController.value = TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
    }
    if (_pageError != null) {
      setState(() => _pageError = null);
    }
  }

  void _submit() {
    int? jumpPage;
    if (widget.showPageJump) {
      final raw = _pageController.text.trim();
      if (raw.isNotEmpty) {
        final parsed = int.tryParse(raw);
        if (parsed == null || parsed < 1) {
          setState(() => _pageError = t.comicList.invalidPageNumber);
          return;
        }
        jumpPage = parsed;
      }
    }

    Navigator.of(context).pop(
      PluginListFilterResult(
        selections: Map<String, String>.from(_selections),
        jumpPage: jumpPage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasFields = _hasVisibleSchemaFields;
    final title = widget.scheme.title.isNotEmpty
        ? widget.scheme.title
        : (!hasFields && widget.showPageJump
              ? t.comicList.jumpToPage
              : t.comicList.filter);

    return CalmDialogSurface(
      title: title,
      icon: !hasFields && widget.showPageJump
          ? Icons.shortcut_rounded
          : Icons.tune_rounded,
      badge: _activeCount > 0 ? '$_activeCount' : null,
      isBottomSheet: widget.isBottomSheet,
      onClose: () => Navigator.of(context).pop(),
      body: _buildBody(context, hasVisibleFields: hasFields),
      actions: [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, {required bool hasVisibleFields}) {
    if (!hasVisibleFields && !widget.showPageJump) {
      return CalmEmptyState(
        icon: Icons.filter_alt_off_rounded,
        title: t.comicList.filter,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final field in widget.scheme.fields) _buildField(context, field),
        if (widget.showPageJump) ...[
          if (hasVisibleFields) ...[
            Divider(height: 1, color: context.calm.border),
            const SizedBox(height: 14),
          ],
          _buildPageJumpField(context),
        ],
      ],
    );
  }

  Widget _buildPageJumpField(BuildContext context) {
    final safeCurrentPage = widget.currentPage < 1 ? 1 : widget.currentPage;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel(
            label: t.comicList.jumpToPage,
            trailing: t.comicList.currentPage(page: safeCurrentPage),
          ),
          const SizedBox(height: 8),
          CalmTextField(
            controller: _pageController,
            hintText: t.comicList.jumpPageHint,
            prefixIcon: Icons.numbers_rounded,
            errorText: _pageError,
            keyboardType: TextInputType.number,
            onChanged: _onPageChanged,
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    );
  }

  Widget _buildField(BuildContext context, PluginChoiceField field) {
    final m = context.calmMetrics;
    final selectedPath =
        field.findPathByValue(_selections[field.key]) ?? const [];
    final visibleLevelOptionSets = field.buildVisibleLevels(
      _selections[field.key],
    );

    if (field.isDropdownField) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          // 不能 stretch：FluentDropdown 以自身宽度作为菜单最小宽度，
          // 被拉满整行时会让菜单宽度超过上限。
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (field.label.isNotEmpty) ...[
              _FieldLabel(label: field.label),
              const SizedBox(height: 6),
            ],
            PluginChoiceDropdown(
              field: field,
              selectedValue: _selections[field.key] ?? '',
              onSelected: (value) {
                setState(() {
                  _selections[field.key] = value;
                });
              },
            ),
          ],
        ),
      );
    }

    if (visibleLevelOptionSets.length == 1 &&
        visibleLevelOptionSets.first.options.length <= 1) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (field.label.isNotEmpty) ...[
            _FieldLabel(label: field.label),
            const SizedBox(height: 8),
          ],
          ...visibleLevelOptionSets.asMap().entries.map((entry) {
            final level = entry.key;
            final filterLevel = entry.value;
            final levelOptions = filterLevel.options;
            final selectedValue = selectedPath.length > filterLevel.pathIndex
                ? selectedPath[filterLevel.pathIndex].value
                : '';
            final levelLabel = level == 0
                ? null
                : level == 1
                ? t.comicList.subCategory
                : t.comicList.levelCategory(level: level + 1);

            return Padding(
              padding: EdgeInsets.only(
                bottom: level == visibleLevelOptionSets.length - 1 ? 0 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (levelLabel != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        levelLabel,
                        style: TextStyle(
                          fontSize: m.micro,
                          height: 1.2,
                          color: context.calm.text3,
                        ),
                      ),
                    ),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: levelOptions.map((option) {
                      final value = option.value;
                      final optionLabel = option.label.isNotEmpty
                          ? option.label
                          : value;
                      return CalmFilterChip(
                        label: optionLabel,
                        selected: selectedValue == value,
                        onSelected: (_) {
                          setState(() {
                            _selections[field.key] = value;
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// 分组小标题：左侧 3px 主色竖条 + 文案，和 CalmSectionHeader 同一套语汇。
class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.trailing});

  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 3,
          height: m.isMobile ? 16 : 12,
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.bodyCompact),
            style: TextStyle(
              fontSize: m.bodyCompact,
              fontWeight: FontWeight.w600,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ),
        if (trailing != null && trailing!.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(
            trailing!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.micro),
            style: TextStyle(
              fontSize: m.micro,
              color: c.text3,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}
