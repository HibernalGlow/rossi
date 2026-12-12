// 通用的标签/分类 Widget
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart' show VenireAdaptiveSheet;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/models/comic_info_action.dart';
import 'package:zephyr/platform/desktop/window_logic.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/comic/favorite_artist_matcher.dart';
import 'package:zephyr/util/comic/favorite_tag_matcher.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/util/layout/quiet_flex.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/icons/icons.dart';

/// 分组名（「其他 / 磁力 / 种子」）的最大宽度。
///
/// 它是外层 Row 里**不受约束**的那一项（`Expanded` 只护住了右边的 `Wrap`），
/// 插件把分组名写长一点就会让整个 Row 溢出 —— 超长分组名与超长 chip 是同一个
/// bug 的两半，所以两处都要夹住。
const double _labelChipMaxWidth = 120;

class AllChipWidget extends StatefulWidget {
  final String comicId;
  final ComicInfoMetadata metadata;
  final String from;
  final bool inline;

  const AllChipWidget({
    super.key,
    required this.comicId,
    required this.metadata,
    required this.from,
    this.inline = false,
  });

  @override
  State<AllChipWidget> createState() => _AllChipWidgetState();
}

class _AllChipWidgetState extends State<AllChipWidget> {
  List<ComicInfoActionItem> get items => widget.metadata.value;
  String get title => widget.metadata.name;

  @override
  Widget build(BuildContext context) {
    final runSpacings = isDesktop ? 5.0 : 8.0;
    // 只订阅这三个字段：历史写入等其他设置变化不能把整片标签重建一遍。
    final defaults = const GlobalSettingState();
    var favoriteSetting = defaults.favoriteArtistSetting;
    var favoriteTagSetting = defaults.favoriteTagSetting;
    var chineseMode = defaults.chineseConvertMode;
    try {
      (favoriteSetting, favoriteTagSetting, chineseMode) = context.select(
        (GlobalSettingCubit cubit) => (
          cubit.state.favoriteArtistSetting,
          cubit.state.favoriteTagSetting,
          cubit.state.chineseConvertMode,
        ),
      );
    } catch (_) {}
    String display(String value) =>
        convertChineseForDisplay(processText(value), mode: chineseMode);
    final processedTitle = display(title);
    // 一整组胶囊共用同一张别名索引：每颗胶囊各建一次的话，一页几十个 tag 就要
    // 把收藏列表扫几十遍。
    final tagIndex = favoriteTagSetting.highlightEnabled
        ? FavoriteTagMatcher.buildAliasIndex(favoriteTagSetting.tags)
        : const <String, FavoriteTag>{};

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) {
        final isFavorite =
            favoriteSetting.highlightEnabled &&
            FavoriteArtistMatcher.chipIsFavorite(
              label: item.name,
              namespaceType: widget.metadata.type,
              namespaceName: widget.metadata.name,
              favoriteArtists: favoriteSetting.artists,
              circleMode: favoriteSetting.circleMode,
            );
        final isFavoriteTag = FavoriteTagMatcher.hitInIndex(
          tagIndex,
          item.name,
        );
        return AllChipItem(
          label: display(item.name),
          isFavorite: isFavorite,
          isFavoriteTag: isFavoriteTag,
          expressive: widget.inline,
          onTap: () => _onTap(item),
          onLongPress: () => _showChipMenu(
            context,
            item,
            isFavoriteArtist: isFavorite,
            isFavoriteTag: isFavoriteTag,
          ),
        );
      }).toList(),
    );
    if (widget.inline) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            processedTitle,
            style: context.theme.textTheme.labelLarge?.copyWith(
              color: context.theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          chips,
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.only(top: runSpacings),
      child: QuietRow(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LabelChip(label: processedTitle),
          const SizedBox(width: 10),
          Expanded(child: chips),
        ],
      ),
    );
  }

  void _showChipMenu(
    BuildContext context,
    ComicInfoActionItem item, {
    required bool isFavoriteArtist,
    required bool isFavoriteTag,
  }) {
    final rawName = item.name.trim();
    VenireAdaptiveSheet.show<void>(
      context: context,
      fitsContent: true,
      builder: (sheetContext, _) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: GlyphIcon(
                AppGlyphs.heart,
                fill: isFavoriteArtist ? 1 : 0,
                color: const Color(0xFFDC2626),
              ),
              title: Text(
                isFavoriteArtist
                    ? t.settings.removeFromFavoriteArtist
                    : t.settings.addToFavoriteArtist,
              ),
              subtitle: Text(rawName),
              onTap: () {
                Navigator.pop(sheetContext);
                final cubit = context.read<GlobalSettingCubit>();
                if (isFavoriteArtist) {
                  cubit.removeFavoriteArtist(rawName);
                  showInfoToast(
                    t.settings.removedFromFavoriteArtist(name: rawName),
                  );
                } else {
                  cubit.addFavoriteArtist(rawName);
                  showSuccessToast(
                    t.settings.addedToFavoriteArtist(name: rawName),
                  );
                }
              },
            ),
            // 收藏 tag 与收藏画师是两件事：同一颗胶囊可以同时是「喜欢的画师」
            // 和「收藏的 tag」，所以两颗菜单项各自独立开关，互不覆盖。
            ListTile(
              leading: GlyphIcon(
                AppGlyphs.sell,
                color: const Color(0xFFF59E0B),
              ),
              title: Text(
                isFavoriteTag
                    ? t.settings.removeFromFavoriteTag
                    : t.settings.addToFavoriteTag,
              ),
              subtitle: Text(rawName),
              onTap: () {
                Navigator.pop(sheetContext);
                final cubit = context.read<GlobalSettingCubit>();
                if (isFavoriteTag) {
                  cubit.removeFavoriteTag(rawName);
                  showInfoToast(t.settings.favoriteTagRemoved(name: rawName));
                } else {
                  cubit.addFavoriteTag(rawName);
                  showSuccessToast(t.settings.favoriteTagAdded(name: rawName));
                }
              },
            ),
            ListTile(
              leading: const GlyphIcon(AppGlyphs.copy),
              title: Text(t.common.copy),
              onTap: () {
                // 插件可用 onLongPress 指定「复制的是另一段文本」：胶囊上显示短名，
                // 真正要拿走的是那串磁力链接/种子标题。
                final copyText = item.onLongPress?.trim().isNotEmpty == true
                    ? item.onLongPress!.trim()
                    : processText(item.name);
                Navigator.pop(sheetContext);
                Clipboard.setData(ClipboardData(text: copyText));
                showSuccessToast(
                  t.comicInfo.copiedToClipboard(
                    name: item.name.let(convertChineseForDisplay),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String processText(String text) {
    if (text.contains('\r')) {
      text = text.replaceAll('\r', '');
    }

    if (text.contains(' ')) {
      text = text.replaceAll(' ', '');
    }

    return text;
  }

  void _onTap(ComicInfoActionItem item) {
    if (item.onTap.isNotEmpty) {
      handleComicInfoAction(context, item.onTap, fallbackPluginId: widget.from);
    }
  }
}

double _chipMinHeight(CalmMetrics m) => m.isMobile ? m.chipHeight : 26;

double _chipVerticalPadding(CalmMetrics m) => m.isMobile ? 7 : 5;

class _LabelChip extends StatelessWidget {
  final String label;

  const _LabelChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final m = context.calmMetrics;
    final c = context.calm;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: _labelChipMaxWidth),
      child: Container(
        constraints: BoxConstraints(minHeight: _chipMinHeight(m)),
        decoration: BoxDecoration(
          color: isDark ? context.theme.colorScheme.primaryContainer : c.bg,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: m.isMobile ? 12 : 10,
          vertical: _chipVerticalPadding(m),
        ),
        child: Center(
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.label),
            style: TextStyle(
              fontSize: m.label,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? context.theme.colorScheme.onPrimaryContainer
                  : c.text3,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ),
      ),
    );
  }
}

/// 一个可点可长按的胶囊，用于渲染插件给的**一段任意文本**（标签、磁力串、种子标题…）。
///
/// 刻意是 public 的（同文件其余都是 `_` 私有）：它是「插件文案再长也不能溢出」这条
/// 契约的落点，`test/comic_info/all_chip_item_test.dart` 直接拿它当判据渲染
/// —— `AllChipWidget` 自己拉不起（要 objectbox / bloc），拿它当被测对象才能把
/// 「超长文案 ⇒ 一行省略、不溢出」钉死。
class AllChipItem extends StatefulWidget {
  final String label;
  final bool isFavorite;

  /// 命中收藏 tag：与 [isFavorite]（喜欢画师）按 M3 角色色分家
  /// （tag = tertiaryContainer，画师 = errorContainer），再靠前缀的 `#` 双路区分。
  final bool isFavoriteTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool expressive;

  const AllChipItem({
    super.key,
    required this.label,
    this.isFavorite = false,
    this.isFavoriteTag = false,
    required this.onTap,
    required this.onLongPress,
    this.expressive = false,
  });

  @override
  State<AllChipItem> createState() => _AllChipItemState();
}

class _AllChipItemState extends State<AllChipItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    if (widget.expressive) {
      return Tooltip(
        message: widget.label,
        triggerMode: TooltipTriggerMode.manual,
        child: GestureDetector(
          onLongPress: widget.onLongPress,
          child: ActionChip(
            label: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            avatar: widget.isFavorite
                ? const GlyphIcon(AppGlyphs.heart, size: 18)
                : widget.isFavoriteTag
                ? const Text('#')
                : null,
            backgroundColor: widget.isFavorite
                ? scheme.secondaryContainer
                : widget.isFavoriteTag
                ? scheme.tertiaryContainer
                : scheme.surfaceContainerLow,
            shape: const StadiumBorder(),
            side: BorderSide.none,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onPressed: widget.onTap,
          ),
        ),
      );
    }
    final primary = scheme.primary;
    final background = context.backgroundColor;
    final isArtist = widget.isFavorite;
    final highlighted = widget.isFavorite || widget.isFavoriteTag;
    final mark = widget.isFavorite
        ? '♥ '
        : (widget.isFavoriteTag ? '# ' : null);
    final highlightContainer = isArtist
        ? scheme.errorContainer
        : scheme.tertiaryContainer;
    final highlightText = isArtist
        ? scheme.onErrorContainer
        : scheme.onTertiaryContainer;

    final borderColor = highlighted
        ? highlightContainer
        : primary.withValues(alpha: _hovering ? 0.9 : 0.55);

    final chipBackground = highlighted
        ? highlightContainer
        : (_hovering ? primary.withValues(alpha: 0.08) : background);

    final textColor = highlighted ? highlightText : primary;

    final m = context.calmMetrics;
    final borderWidth = highlighted ? 1.5 : 1.0;
    final verticalPadding = (_chipVerticalPadding(m) - borderWidth).clamp(
      0.0,
      double.infinity,
    );

    return Tooltip(
      message: widget.label,
      waitDuration: const Duration(milliseconds: 600),
      triggerMode: TooltipTriggerMode.manual,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            constraints: BoxConstraints(minHeight: _chipMinHeight(m)),
            decoration: BoxDecoration(
              color: chipBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: [
                BoxShadow(
                  color: context.textColor.withValues(
                    alpha: highlighted ? 0.22 : (_hovering ? 0.28 : 0.18),
                  ),
                  blurRadius: _hovering ? 10 : 6,
                  offset: const Offset(0, 2),
                  spreadRadius: _hovering ? 0.5 : 0,
                ),
              ],
            ),
            padding: EdgeInsets.symmetric(
              horizontal: m.isMobile ? 13 : 11,
              vertical: verticalPadding,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: QuietRow(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mark != null)
                    Text(
                      mark,
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(m.label),
                      style: TextStyle(
                        color: highlightText,
                        fontSize: m.label,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(m.label),
                      style: TextStyle(
                        fontSize: m.label,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                        color: textColor,
                        fontWeight: highlighted
                            ? FontWeight.w700
                            : FontWeight.normal,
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
