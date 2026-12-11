import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/icons.dart';
/// 阅读器外部源（如 Ptilo）专属动作岛（ADR-0015 / MD3E）：
///
/// 为什么把外部源动作做成独立语义色胶囊，而不是混在 Rossi 的版式/窗口按钮里：
/// 1. 认知分区清晰：Rossi 负责「阅读体验（缩放、旋转、双页、超分、翻译）」，
///    Ptilo 负责「作品关系（收藏、Keep、稍后再看、原图下载、画师工作区、标签搜图）」；
/// 2. 窄屏下与顶栏返回/标题分离后，作为独立悬浮胶囊挂在次级行，避免挤压标题或溢出隐藏；
/// 3. 激活态按 MD3E 规范做圆钮(24)→圆角矩形(14) 形状变形与语义容器色切换，反馈明确且零过冲。
class ReaderExternalSourceActions extends StatefulWidget {
  const ReaderExternalSourceActions({
    super.key,
    required this.source,
    required this.comicId,
    this.floatingPill = false,
    this.buttonSize = 44,
  });

  final String source;
  final String comicId;

  /// 为 true 时自带 MD3E 悬浮胶囊底壳（供窄屏次级行或独立岛使用）；
  /// 为 false 时作为行内紧凑组嵌在顶栏或底栏工具岛内。
  final bool floatingPill;

  /// 单个动作按钮的见方尺寸（默认 44dp，适配顶栏与移动端底栏触摸热区）。
  final double buttonSize;

  static final Map<String, _ExternalActionSnapshot> _sessionCache = {};

  static String _cacheKey(String source, String comicId) =>
      '${source.trim()}::${comicId.trim()}';

  static bool hasActionsFor(String source, String comicId) {
    final entry = ExternalReaderMediaRegistry.instance.lookup(source, comicId);
    if (entry == null) return false;
    return entry.onToggleBookmark != null ||
        entry.onToggleKeep != null ||
        entry.onToggleWatchLater != null ||
        entry.onDownload != null ||
        entry.onOpenAuthor != null ||
        (entry.tags.isNotEmpty && entry.onOpenTag != null);
  }

  @override
  State<ReaderExternalSourceActions> createState() =>
      _ReaderExternalSourceActionsState();
}

class _ExternalActionSnapshot {
  const _ExternalActionSnapshot({
    required this.bookmarked,
    required this.kept,
    required this.watchLater,
    required this.downloaded,
  });

  final bool bookmarked;
  final bool kept;
  final bool watchLater;
  final bool downloaded;
}

class _ReaderExternalSourceActionsState
    extends State<ReaderExternalSourceActions> {
  bool _bookmarked = false;
  bool _kept = false;
  bool _watchLater = false;
  bool _downloaded = false;
  bool _busyBookmark = false;
  bool _busyKeep = false;
  bool _busyWatchLater = false;
  bool _busyDownload = false;

  ExternalReaderMediaEntry? get _entry => ExternalReaderMediaRegistry.instance
      .lookup(widget.source, widget.comicId);

  @override
  void initState() {
    super.initState();
    _syncFromEntry();
  }

  @override
  void didUpdateWidget(covariant ReaderExternalSourceActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source ||
        oldWidget.comicId != widget.comicId) {
      _syncFromEntry();
    }
  }

  void _syncFromEntry() {
    final cached =
        ReaderExternalSourceActions
            ._sessionCache[ReaderExternalSourceActions._cacheKey(
          widget.source,
          widget.comicId,
        )];
    if (cached != null) {
      _bookmarked = cached.bookmarked;
      _kept = cached.kept;
      _watchLater = cached.watchLater;
      _downloaded = cached.downloaded;
      return;
    }
    final entry = _entry;
    _bookmarked = entry?.initialBookmarked ?? false;
    _kept = entry?.initialKept ?? false;
    _watchLater = entry?.initialWatchLater ?? false;
    _downloaded = false;
  }

  void _saveCache() {
    ReaderExternalSourceActions
        ._sessionCache[ReaderExternalSourceActions._cacheKey(
      widget.source,
      widget.comicId,
    )] = _ExternalActionSnapshot(
      bookmarked: _bookmarked,
      kept: _kept,
      watchLater: _watchLater,
      downloaded: _downloaded,
    );
  }

  Future<void> _handleBookmark() async {
    final cb = _entry?.onToggleBookmark;
    if (cb == null || _busyBookmark) return;
    setState(() => _busyBookmark = true);
    try {
      final next = await cb();
      if (mounted) {
        setState(() => _bookmarked = next);
        _saveCache();
      }
    } finally {
      if (mounted) setState(() => _busyBookmark = false);
    }
  }

  Future<void> _handleKeep() async {
    final cb = _entry?.onToggleKeep;
    if (cb == null || _busyKeep) return;
    setState(() => _busyKeep = true);
    try {
      final next = await cb();
      if (mounted) {
        setState(() => _kept = next);
        _saveCache();
      }
    } finally {
      if (mounted) setState(() => _busyKeep = false);
    }
  }

  Future<void> _handleWatchLater() async {
    final cb = _entry?.onToggleWatchLater;
    if (cb == null || _busyWatchLater) return;
    setState(() => _busyWatchLater = true);
    try {
      final next = await cb();
      if (mounted) {
        setState(() => _watchLater = next);
        _saveCache();
      }
    } finally {
      if (mounted) setState(() => _busyWatchLater = false);
    }
  }

  Future<void> _handleDownload() async {
    final cb = _entry?.onDownload;
    if (cb == null || _busyDownload) return;
    setState(() => _busyDownload = true);
    try {
      final ok = await cb();
      if (mounted) {
        setState(() => _downloaded = ok);
        _saveCache();
        showInfoToast(
          ok ? t.download.statusWaiting : t.error.downloadFailed,
          context: context,
        );
      }
    } catch (_) {
      if (mounted) showInfoToast(t.error.downloadFailed, context: context);
    } finally {
      if (mounted) setState(() => _busyDownload = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry;
    if (entry == null) return const SizedBox.shrink();

    final hasBookmark = entry.onToggleBookmark != null;
    final hasKeep = entry.onToggleKeep != null;
    final hasWatchLater = entry.onToggleWatchLater != null;
    final hasDownload = entry.onDownload != null;
    final hasAuthor = entry.onOpenAuthor != null;
    final hasTags = entry.tags.isNotEmpty && entry.onOpenTag != null;

    if (!hasBookmark &&
        !hasKeep &&
        !hasWatchLater &&
        !hasDownload &&
        !hasAuthor &&
        !hasTags) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final size = widget.buttonSize;
    final buttons = <Widget>[
      if (hasBookmark)
        _ExpressiveSourceActionButton(
          key: const ValueKey('reader_external_bookmark_btn'),
          tooltip: _bookmarked ? '取消收藏' : '收藏到 Ptilo',
          icon: _bookmarked
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          active: _bookmarked,
          busy: _busyBookmark,
          activeBg: scheme.primaryContainer,
          activeFg: scheme.onPrimaryContainer,
          size: size,
          onPressed: _handleBookmark,
        ),
      if (hasKeep)
        _ExpressiveSourceActionButton(
          key: const ValueKey('reader_external_keep_btn'),
          tooltip: _kept ? '已留存 Keep' : '留存 Keep',
          icon: _kept
              ? Icons.bookmark_added_rounded
              : Icons.bookmark_add_outlined,
          active: _kept,
          busy: _busyKeep,
          activeBg: scheme.tertiaryContainer,
          activeFg: scheme.onTertiaryContainer,
          size: size,
          onPressed: _handleKeep,
        ),
      if (hasWatchLater)
        _ExpressiveSourceActionButton(
          key: const ValueKey('reader_external_watch_later_btn'),
          tooltip: _watchLater ? '移出稍后再看' : '加入稍后再看',
          icon: _watchLater
              ? Icons.watch_later_rounded
              : Icons.watch_later_outlined,
          active: _watchLater,
          busy: _busyWatchLater,
          activeBg: scheme.secondaryContainer,
          activeFg: scheme.onSecondaryContainer,
          size: size,
          onPressed: _handleWatchLater,
        ),
      if (hasDownload)
        _ExpressiveSourceActionButton(
          key: const ValueKey('reader_external_download_btn'),
          tooltip: _downloaded
              ? t.download.statusWaiting
              : t.comicInfo.download,
          icon: _downloaded
              ? Icons.download_done_rounded
              : Icons.download_rounded,
          active: _downloaded,
          busy: _busyDownload,
          activeBg: scheme.secondaryContainer,
          activeFg: scheme.onSecondaryContainer,
          size: size,
          onPressed: _handleDownload,
        ),
      if (hasAuthor)
        _ExpressiveSourceActionButton(
          key: const ValueKey('reader_external_author_btn'),
          tooltip: (entry.artistName ?? '').trim().isNotEmpty
              ? '打开画师：${entry.artistName}'
              : '打开画师工作区',
          icon: Icons.person_outline_rounded,
          active: false,
          busy: false,
          activeBg: scheme.secondaryContainer,
          activeFg: scheme.onSecondaryContainer,
          size: size,
          onPressed: () {
            entry.onOpenAuthor?.call();
            Navigator.maybePop(context);
          },
        ),
      if (hasTags) _ReaderExternalTagsButton(entry: entry, size: size),
    ];

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          buttons[i],
        ],
      ],
    );

    if (!widget.floatingPill) {
      return row;
    }

    return Material(
      color: scheme.surfaceContainerLow,
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: row,
        ),
      ),
    );
  }
}

class _ExpressiveSourceActionButton extends StatelessWidget {
  const _ExpressiveSourceActionButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.busy,
    required this.activeBg,
    required this.activeFg,
    required this.size,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final bool busy;
  final Color activeBg;
  final Color activeFg;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = ExpressiveMotion.duration(
      context,
      ExpressiveMotion.effectDuration,
    );
    // MD3E 形状变形：常态圆钮 (24) → 激活态柔和方圆 (14)，使用临界阻尼 easeOut 防止圆角过冲。
    final radius = BorderRadius.circular(active ? 14 : 24);
    final bg = active ? activeBg : scheme.surfaceContainerHigh;
    final fg = active ? activeFg : scheme.onSurfaceVariant;

    return Tooltip(
      message: tooltip,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOut,
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: radius),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onPressed,
            borderRadius: radius,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    )
                  : VenireAutoGlyphIcon.fromIconData(icon, size: 20, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderExternalTagsButton extends StatelessWidget {
  const _ReaderExternalTagsButton({required this.entry, required this.size});

  final ExternalReaderMediaEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tags = entry.tags.where((t) => t.trim().isNotEmpty).take(16).toList();
    return CommonPopupBox<void>(
      targetBuilder: (open) => Tooltip(
        message: '作品标签（点击检索）',
        child: SizedBox(
          width: size,
          height: size,
          child: Material(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('reader_external_tags_btn'),
              onTap: open,
              child: GlyphIcon(AppGlyphs.sell, size: 20, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
      popupBuilder: (popupContext) => CommonPopupMenu(
        maxWidth: 280,
        items: [
          for (final tag in tags)
            CommonPopupMenuItem(
              label: '#$tag',
              onPressed: () {
                entry.onOpenTag?.call(tag);
                Navigator.maybePop(context);
              },
            ),
        ],
      ),
    );
  }
}
