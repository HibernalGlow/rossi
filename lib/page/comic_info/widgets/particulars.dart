import 'dart:io';

import 'package:zephyr/widgets/comic_cover_transition.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    show ComicInfo, ComicInfoActionItem;
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

class ComicParticularsWidget extends StatelessWidget {
  final ComicCoverFlight? coverFlight;
  final ComicInfo? comicInfo;
  final String from;
  final ComicEntryType type;
  final VoidCallback? onContinueRead;
  final VoidCallback? onCoverTap;
  final bool wideDesktop;
  final Widget? desktopPrimaryAction;
  final Widget? desktopLeftExtra;
  final Animation<double> reveal;
  final Widget? desktopInlineActions;
  final Widget? desktopDetails;

  const ComicParticularsWidget({
    super.key,
    this.coverFlight,
    required this.comicInfo,
    required this.from,
    required this.type,
    this.onContinueRead,
    this.onCoverTap,
    this.wideDesktop = false,
    this.desktopPrimaryAction,
    this.desktopLeftExtra,
    this.reveal = kAlwaysCompleteAnimation,
    this.desktopInlineActions,
    this.desktopDetails,
  });

  static double coverHeight(double width, {required bool wideDesktop}) =>
      wideDesktop && width >= 820
      ? 320
      : width < 520
      ? 220
      : 230;

  @override
  Widget build(BuildContext context) {
    final comic = comicInfo;
    final pictureInfo = comic == null
        ? null
        : PictureInfo(
            from: from,
            url: comic.cover.url,
            path: comic.cover.path,
            chapterId: '',
            pictureType: PictureType.cover,
            cartoonId: comic.id,
          );

    return SizedBox(
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = wideDesktop && constraints.maxWidth >= 820;
          final height = coverHeight(
            constraints.maxWidth,
            wideDesktop: wideDesktop,
          );
          final framedCover = _framedCover(
            context,
            pictureInfo == null
                ? SizedBox(
                    width: height * .75,
                    height: height,
                    child: coverFlight?.canFly == true
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: coverFlight!.preview,
                          )
                        : CalmSkeletonBox(height: height, radius: 16),
                  )
                : Cover(
                    pictureInfo: pictureInfo,
                    preview: coverFlight?.canFly == true
                        ? coverFlight!.preview
                        : null,
                    height: height,
                    onTap: onCoverTap,
                  ),
          );
          final info = comic == null
              ? _PendingInfo(
                  preview: coverFlight,
                  inlineActions: isWide ? desktopInlineActions : null,
                  from: from,
                  largeTitle: isWide,
                )
              : _InfoColumn(
                  comicInfo: comic,
                  reveal: reveal,
                  from: from,
                  type: type,
                  onContinueRead: onContinueRead,
                  inlineActions: isWide ? desktopInlineActions : null,
                  largeTitle: isWide,
                );
          if (isWide) {
            // 320 * 3 / 4 = 240，确保封面、主阅读按钮与左侧创作者卡片严格等宽。
            final coverWidth = height / 4 * 3;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: coverWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      framedCover,
                      if (desktopPrimaryAction != null) ...[
                        const SizedBox(height: 12),
                        desktopPrimaryAction!,
                      ],
                      if (desktopLeftExtra != null) ...[
                        const SizedBox(height: 12),
                        desktopLeftExtra!,
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      info,
                      if (desktopDetails != null) ...[
                        const SizedBox(height: 14),
                        desktopDetails!,
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          final compact = constraints.maxWidth < 520;
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(child: framedCover),
                const SizedBox(height: 16),
                info,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              framedCover,
              const SizedBox(width: 16),
              Expanded(child: info),
            ],
          );
        },
      ),
    );
  }

  /// 封面外框：柔和弥散投影，让封面从画布上“浮”起来一格。
  Widget _framedCover(BuildContext context, Widget cover) {
    final framed = DecoratedBox(
      decoration: comicCoverFrame(context),
      child: cover,
    );
    return coverFlight?.destination(context, framed) ?? framed;
  }
}

class _InfoColumn extends StatefulWidget {
  const _InfoColumn({
    required this.comicInfo,
    required this.reveal,
    required this.from,
    required this.type,
    required this.onContinueRead,
    this.inlineActions,
    this.largeTitle = false,
  });

  final ComicInfo comicInfo;
  final Animation<double> reveal;
  final String from;
  final ComicEntryType type;
  final VoidCallback? onContinueRead;
  final Widget? inlineActions;
  final bool largeTitle;

  @override
  State<_InfoColumn> createState() => _InfoColumnState();
}

class _InfoColumnState extends State<_InfoColumn> {
  int? _storageSize;

  @override
  void initState() {
    super.initState();
    if (widget.type == ComicEntryType.download) {
      _calculateStorageSize();
    }
  }

  Future<void> _calculateStorageSize() async {
    try {
      final downloadPath = await getDownloadPath();
      int totalSize = 0;
      var foundDirectory = false;

      for (final storagePath in await _storageRoots(downloadPath)) {
        final dir = Directory(storagePath);
        try {
          if (!await dir.exists()) continue;
          foundDirectory = true;
          await for (final entity in dir.list(
            recursive: true,
            followLinks: false,
          )) {
            if (entity is File) {
              try {
                totalSize += await entity.length();
              } on FileSystemException {
                continue;
              }
            }
          }
        } on FileSystemException {
          // 某个历史目录不可访问时，继续统计其他兼容目录。
        }
      }

      if (foundDirectory && mounted) {
        setState(() => _storageSize = totalSize);
      }
    } catch (e, st) {
      logger.e(e, stackTrace: st);
      // ignore errors
    }
  }

  Future<List<String>> _storageRoots(String downloadPath) async {
    final roots = <String, String>{};
    void addRoot(String path) {
      final normalized = p.normalize(p.absolute(path));
      final key = BreezePlatform.isWindows
          ? normalized.toLowerCase()
          : normalized;
      roots[key] = normalized;
    }

    final comicId = widget.comicInfo.id.trim();
    final sourceCandidates = <String>{
      widget.from.trim(),
      normalizePluginId(widget.from),
    }..removeWhere((source) => source.isEmpty);

    for (final source in sourceCandidates) {
      // 当前下载布局：hash(from)/hash(cartoonId)。
      try {
        addRoot(
          p.join(
            downloadPath,
            encodePath(path: source),
            encodePath(path: comicId),
          ),
        );
      } catch (e, st) {
        logger.e(e, stackTrace: st);
        // Rust 编码服务尚未就绪时，仍继续统计历史目录。
      }

      // c703e334 产生的旧编码目录。
      try {
        addRoot(
          p.join(downloadPath, source, 'original', encodePath(path: comicId)),
        );
      } catch (_) {}

      // 更早的未编码目录。
      addRoot(p.join(downloadPath, source, 'original', comicId));
    }

    // 旧数据库记录可能保存了当时实际使用的绝对 storageRoot。
    for (final source in sourceCandidates) {
      // 只取 storageRoot：不把 chapters/detailJson 这些大列拉进 UI isolate。
      final rows = await database.downloads.getShelfByKeys([
        '$source:$comicId',
      ]);
      final storedRoot = rows.isEmpty ? '' : rows.first.storageRoot.trim();
      if (storedRoot.isNotEmpty && p.isAbsolute(storedRoot)) {
        addRoot(storedRoot);
      }
    }

    return roots.values.toList();
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoHeading(
          from: widget.from,
          title: widget.comicInfo.title,
          largeTitle: widget.largeTitle,
          storageLabel: _storageSize == null
              ? null
              : _formatFileSize(_storageSize!),
        ),
        if (widget.comicInfo.titleMeta.isNotEmpty) ...[
          const SizedBox(height: 12),
          FadeTransition(
            opacity: widget.reveal,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.comicInfo.titleMeta
                  .map((item) => _MetaPill(item: item))
                  .toList(),
            ),
          ),
        ],
        if (widget.inlineActions != null) ...[
          const SizedBox(height: 14),
          widget.inlineActions!,
        ],
        _ContinueReadingBanner(onContinueRead: widget.onContinueRead),
      ],
    );
  }
}

class _InfoHeading extends ConsumerWidget {
  const _InfoHeading({
    required this.from,
    required this.title,
    required this.largeTitle,
    this.storageLabel,
  });
  final String from;
  final String? title;
  final bool largeTitle;
  final String? storageLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displaySource = ref.watch(
      pluginRegistryProvider.select(
        (registry) => registry.pluginName(_normalizePluginId(from)),
      ),
    );
    final c = context.calm;
    final m = context.calmMetrics;
    final titleStyle = TextStyle(
      fontSize: m.isMobile ? m.titleLarge : (largeTitle ? 21 : 19),
      fontWeight: largeTitle ? FontWeight.w700 : FontWeight.w600,
      height: largeTitle ? 1.28 : 1.25,
      letterSpacing: -0.2,
      color: c.text,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _InfoPill(icon: Icons.extension_outlined, label: displaySource),
            if (storageLabel != null)
              _InfoPill(icon: Icons.storage_rounded, label: storageLabel!),
          ],
        ),
        const SizedBox(height: 12),
        if (title case final value?)
          SelectableText(value.let(convertChineseForDisplay), style: titleStyle)
        else
          const CalmSkeletonBox(width: 152, height: 20),
      ],
    );
  }

  String _normalizePluginId(String raw) {
    var value = raw.trim();
    while (value.length >= 2 && value.startsWith('(') && value.endsWith(')')) {
      value = value.substring(1, value.length - 1).trim();
    }
    return value;
  }
}

class _PendingInfo extends StatelessWidget {
  const _PendingInfo({
    required this.preview,
    required this.from,
    required this.largeTitle,
    this.inlineActions,
  });
  final ComicCoverFlight? preview;
  final String from;
  final bool largeTitle;
  final Widget? inlineActions;

  @override
  Widget build(BuildContext context) {
    final metrics = context.calmMetrics;
    final chipHeight = metrics.isMobile ? metrics.chipHeight : 26.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoHeading(
          from: from,
          title: preview?.title.trim().isNotEmpty == true
              ? preview!.title
              : null,
          largeTitle: largeTitle,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final width in const [96.0, 72.0])
              CalmSkeletonBox(
                width: width,
                height: chipHeight,
                radius: chipHeight / 2,
              ),
          ],
        ),
        if (inlineActions != null) ...[
          const SizedBox(height: 14),
          inlineActions!,
        ],
      ],
    );
  }
}

class _ContinueReadingBanner extends StatefulWidget {
  const _ContinueReadingBanner({required this.onContinueRead});

  final VoidCallback? onContinueRead;

  @override
  State<_ContinueReadingBanner> createState() => _ContinueReadingBannerState();
}

class _ContinueReadingBannerState extends State<_ContinueReadingBanner> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<StringSelectCubit, String, String>(
      selector: (state) => state,
      builder: (context, stringSelectDate) {
        if (stringSelectDate.isEmpty) {
          return const SizedBox.shrink();
        }
        final c = context.calm;
        final m = context.calmMetrics;
        final clickable = widget.onContinueRead != null;
        final hovering = _hovered && clickable;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: MouseRegion(
            cursor: clickable
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onContinueRead,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: hovering
                      ? c.accent.withValues(alpha: 0.16)
                      : c.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: hovering
                        ? c.accentBorder
                        : c.accent.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: m.isMobile ? 36 : 32,
                      height: m.isMobile ? 36 : 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.history_rounded,
                        size: m.isMobile ? 20 : 17,
                        color: c.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t.comicInfo.readHistory,
                            textHeightBehavior: kCalmTextHeightBehavior,
                            strutStyle: calmStrut(m.micro),
                            style: TextStyle(
                              fontSize: m.micro,
                              fontWeight: FontWeight.w600,
                              color: c.accent,
                              height: 1.2,
                              leadingDistribution: TextLeadingDistribution.even,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stringSelectDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textHeightBehavior: kCalmTextHeightBehavior,
                            strutStyle: calmStrut(m.bodyCompact),
                            style: TextStyle(
                              fontSize: m.bodyCompact,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                              height: 1.2,
                              leadingDistribution: TextLeadingDistribution.even,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (clickable) ...[
                      const SizedBox(width: 8),
                      Text(
                        t.comicInfo.continueRead,
                        textHeightBehavior: kCalmTextHeightBehavior,
                        strutStyle: calmStrut(m.label),
                        style: TextStyle(
                          fontSize: m.label,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                          height: 1.2,
                          leadingDistribution: TextLeadingDistribution.even,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.play_arrow_rounded,
                        size: m.isMobile ? 20 : 18,
                        color: c.accent,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.item});

  final ComicInfoActionItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final pill = Container(
      constraints: BoxConstraints(minHeight: m.isMobile ? m.chipHeight : 26),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: Text(
          item.name.let(convertChineseForDisplay),
          textAlign: TextAlign.center,
          softWrap: true,
          textHeightBehavior: kCalmTextHeightBehavior,
          strutStyle: calmStrut(m.label),
          style: TextStyle(
            fontSize: m.label,
            fontWeight: FontWeight.w500,
            color: c.text2,
            height: 1.2,
            leadingDistribution: TextLeadingDistribution.even,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );

    return GestureDetector(
      onLongPress: () async {
        final copyText = item.onLongPress?.trim().isNotEmpty == true
            ? item.onLongPress!.trim()
            : item.name;
        await Clipboard.setData(ClipboardData(text: copyText));
        showSuccessToast(
          t.comicInfo.copied(label: item.name.let(convertChineseForDisplay)),
        );
      },
      child: pill,
    );
  }
}

/// 头部信息胶囊：插件来源 / 本地占用，柔底无硬边框。
class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Container(
      constraints: BoxConstraints(minHeight: m.isMobile ? m.chipHeight : 24),
      padding: EdgeInsets.symmetric(horizontal: m.isMobile ? 10 : 9),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: m.isMobile ? 16 : 12, color: c.text3),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              fontWeight: FontWeight.w500,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
