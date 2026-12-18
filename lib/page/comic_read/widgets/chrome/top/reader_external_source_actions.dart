import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup, ConnectedButtonItem, ConnectedButtonSize, ConnectedButtonStyle, M3ELoadingIndicator, VenireMoreMenuItem;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/widgets/toast.dart';

/// 阅读器外部源（如 Ptilo）专属动作岛（ADR-0015 / MD3E）：
///
/// 采用 Venire 公共 [ConnectedButtonGroup] 连接按钮组呈现作品级操作
/// （收藏、Keep、稍后再看、原图下载、画师工作区、标签搜图），
/// 消除旧版多颗孤立圆钮并排造成的碎片感。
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

  /// 为 true 时自带 MD3E 悬浮胶囊底壳（供窄屏次级行或底栏独立岛使用）；
  /// 为 false 时作为行内紧凑连接按钮组嵌在顶栏工具岛内。
  final bool floatingPill;

  /// 单个动作按钮高度（默认 44dp，适配顶栏与移动端底栏触摸热区）。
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
    _busyDownload = false;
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
    // Browser selections have one-off IDs and never need persistent action state.
    if (widget.source == 'webpage') return;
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
    final entry = _entry;
    final cb = entry?.onDownload;
    if (cb == null || _busyDownload) return;
    setState(() => _busyDownload = true);
    try {
      final ok = await cb();
      if (mounted && identical(_entry, entry)) {
        setState(() => _downloaded = ok);
        _saveCache();
        showInfoToast(
          ok ? _downloadSuccess : t.error.downloadFailed,
          context: context,
        );
      }
    } catch (_) {
      if (mounted && identical(_entry, entry)) {
        showInfoToast(t.error.downloadFailed, context: context);
      }
    } finally {
      if (mounted && identical(_entry, entry)) {
        setState(() => _busyDownload = false);
      }
    }
  }

  String get _downloadSuccess => widget.source == 'webpage'
      ? t.download.notificationCompleteTitle
      : t.download.statusWaiting;

  Widget _iconOrSpinner(IconData icon, bool busy) {
    if (busy) {
      return const M3ELoadingIndicator(size: 24);
    }
    return VenireAutoGlyphIcon.fromIconData(icon, size: 19);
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
    final tags = entry.tags.where((tag) => tag.trim().isNotEmpty).take(16).toList();
    final hasTags = tags.isNotEmpty && entry.onOpenTag != null;

    if (!hasBookmark &&
        !hasKeep &&
        !hasWatchLater &&
        !hasDownload &&
        !hasAuthor &&
        !hasTags) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final items = <ConnectedButtonItem>[
      if (hasBookmark)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_bookmark_btn'),
          tooltip: _bookmarked ? '取消收藏' : '收藏到 Ptilo',
          icon: _iconOrSpinner(
            _bookmarked
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            _busyBookmark,
          ),
          selected: _bookmarked,
          enabled: !_busyBookmark,
          onPressed: _handleBookmark,
        ),
      if (hasKeep)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_keep_btn'),
          tooltip: _kept ? '已留存 Keep' : '留存 Keep',
          icon: _iconOrSpinner(
            _kept
                ? Icons.bookmark_added_rounded
                : Icons.bookmark_add_outlined,
            _busyKeep,
          ),
          selected: _kept,
          enabled: !_busyKeep,
          onPressed: _handleKeep,
        ),
      if (hasWatchLater)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_watch_later_btn'),
          tooltip: _watchLater ? '移出稍后再看' : '加入稍后再看',
          icon: _iconOrSpinner(
            _watchLater
                ? Icons.watch_later_rounded
                : Icons.watch_later_outlined,
            _busyWatchLater,
          ),
          selected: _watchLater,
          enabled: !_busyWatchLater,
          onPressed: _handleWatchLater,
        ),
      if (hasDownload)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_download_btn'),
          tooltip: _downloaded
              ? _downloadSuccess
              : widget.source == 'webpage'
              ? t.reader.readWhileDownloading
              : t.comicInfo.download,
          icon: _iconOrSpinner(
            _downloaded
                ? Icons.download_done_rounded
                : Icons.download_rounded,
            _busyDownload,
          ),
          selected: _downloaded,
          enabled: !_busyDownload,
          onPressed: _handleDownload,
        ),
      if (hasAuthor)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_author_btn'),
          tooltip: (entry.artistName ?? '').trim().isNotEmpty
              ? '打开画师：${entry.artistName}'
              : '打开画师工作区',
          icon: VenireAutoGlyphIcon.fromIconData(
            Icons.person_outline_rounded,
            size: 19,
          ),
          onPressed: () {
            entry.onOpenAuthor?.call();
            Navigator.maybePop(context);
          },
        ),
      if (hasTags)
        ConnectedButtonItem(
          key: const ValueKey('reader_external_tags_btn'),
          tooltip: '作品标签（点击检索）',
          icon: const GlyphIcon(AppGlyphs.sell, size: 19),
          menuItemsBuilder: (_) => [
            for (final tag in tags)
              VenireMoreMenuItem(
                label: '#$tag',
                onPressed: () {
                  entry.onOpenTag?.call(tag);
                  Navigator.maybePop(context);
                },
              ),
          ],
        ),
    ];

    final group = ConnectedButtonGroup(
      height: widget.buttonSize,
      size: widget.buttonSize <= 40
          ? ConnectedButtonSize.m
          : ConnectedButtonSize.l,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      items: items,
    );

    if (!widget.floatingPill) {
      return group;
    }

    return Material(
      color: scheme.surfaceContainerLow,
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: group,
        ),
      ),
    );
  }
}
