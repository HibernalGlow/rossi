import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:path/path.dart' as file_path;

import 'package:zephyr/page/comic_read/widgets/image/enhanced_online_page.dart';
import 'package:zephyr/page/comic_read/widgets/image/reader_image_context_menu.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/reader/auto_trim_settings.dart';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/comic_read.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/model/page_split.dart';
import 'package:zephyr/page/comic_read/model/reader_presentation.dart';
import 'package:zephyr/page/comic_read/widgets/magnifier/reader_magnifier_source.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/ambient_image_sampler.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/reader/animated_local_page.dart';
import 'package:zephyr/reader/image_surface.dart';
import 'package:zephyr/reader/page_animation.dart';
import 'package:zephyr/page/comic_read/model/current_page_image_info.dart';
import 'package:zephyr/reader/neighbor_page_prefetch.dart';
import 'package:zephyr/video/model/video_media_kind.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/video/service/video_progress_store.dart';
import 'package:zephyr/workspace/widgets/reader/workspace_reader_fullscreen_scope.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/service/reader/external_reader_media_resolver.dart';
import 'package:zephyr/video/view/video_page_surface.dart';
import 'package:zephyr/video/view/rossi_reader_video_navigation.dart';
import 'package:zephyr/widgets/picture_bloc/bloc/picture_bloc.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';

import 'package:venire_assets/venire_assets.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ELoadingIndicator;

class ReadImageWidget extends StatefulWidget {
  final PictureInfo pictureInfo;
  final int index;
  final bool isColumn;
  final int? cacheIndex;
  final int? displayNumber;
  final Alignment imageAlignment;

  /// 顶栏缩放/旋转面板算好的「这一页画多大」（未旋转的图片自身尺寸）；
  /// null 表示呈现层没参与，按老逻辑铺满宽度。
  final Size? paintSize;

  /// 横长页被拆成两格时，这一格只画原图的哪一半；[PageSlice.full] 即整页。
  ///
  /// 只往静态图那两条渲染路（[ImageSurface] / [ImageDisplay]）传下去：动图与视频
  /// 不参与拆分，给它们裁半页只会把动图变成一张不会动的半图。
  final PageSlice slice;

  /// 这一格是不是当前槽位；`null` = 由本 widget 自己按老规则判（`localIndex` 比
  /// `currentSlot`）。
  ///
  /// 行模式必须显式传：横长页拆成两半以后，同一个源页会占**两个**槽位，两半的
  /// `localIndex` 相同，老规则会把它们同时判成当前页 —— 两个 `ImageSurface` 一起
  /// 向唯一的 presenter 推帧，就是下面写过的「同一张 CVPixelBuffer 交替覆写 =
  /// 红黄闪」。槽位号是唯一的，按它判只会剩下一个驱动者。
  /// 列模式与其它调用方不传，行为与今天逐字一致。
  final bool? slotIsCurrent;

  const ReadImageWidget({
    super.key,
    required this.pictureInfo,
    required this.index,
    required this.isColumn,
    this.cacheIndex,
    this.displayNumber,
    this.imageAlignment = Alignment.center,
    this.paintSize,
    this.slice = PageSlice.full,
    this.slotIsCurrent,
  });

  @override
  State<ReadImageWidget> createState() => _ReadImageWidgetState();
}

class _ReadImageWidgetState extends State<ReadImageWidget> {
  int get displayIndex => widget.displayNumber ?? widget.index + 1;
  int get cacheIndex => widget.cacheIndex ?? widget.index;
  bool get isColumn => widget.isColumn;

  // ── 放大镜取样窗口：这一页「画在哪」+「像素从哪取」──────────────────────
  //
  // 报告口径与渲染同源，所以挂在这里而不是另找一处：这一页在屏幕上的落位只有
  // 本 widget 自己说得清（`paintSize`、对齐、半页拆分都在这里），而取样要的
  // 字节两条渲染路各有一套（在线是磁盘文件，本地是 `PageSource.getPageBytes`）。
  final GlobalKey _magnifierBoxKey = GlobalKey();

  bool _magnifierReportScheduled = false;

  /// 这一页在磁盘上的路径；只有在线那一路有，本地页走字节。
  String? _magnifierFilePath;
  String? _thumbnailLocalPath;
  int _thumbnailResolveGen = 0;

  late final Future<VideoSettings> _videoSettingsLoadFuture = VideoSettingsStore
      .instance
      .load();

  @override
  void initState() {
    super.initState();
    _thumbnailLocalPath = _readInitialThumbnailPath();
    if (_thumbnailLocalPath == null) {
      _resolveThumbnailIfAvailable();
    }
  }

  @override
  void didUpdateWidget(covariant ReadImageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pictureInfo.url != widget.pictureInfo.url ||
        oldWidget.pictureInfo.cartoonId != widget.pictureInfo.cartoonId ||
        oldWidget.index != widget.index) {
      _thumbnailLocalPath = _readInitialThumbnailPath();
      if (_thumbnailLocalPath == null) {
        _resolveThumbnailIfAvailable();
      }
    }
  }

  String? _readInitialThumbnailPath() {
    if (widget.pictureInfo.extern['isLocalGpu'] == true) return null;
    final fromExtern =
        (widget.pictureInfo.extern['thumbnailPath'] as String?)?.trim() ?? '';
    if (fromExtern.isNotEmpty) return fromExtern;
    final entry = ExternalReaderMediaRegistry.instance.lookup(
      widget.pictureInfo.from,
      widget.pictureInfo.cartoonId,
    );
    final mapped = entry?.pageThumbnailPaths[widget.index]?.trim() ?? '';
    return mapped.isNotEmpty ? mapped : null;
  }

  void _resolveThumbnailIfAvailable() {
    if (widget.pictureInfo.extern['isLocalGpu'] == true) return;
    final from = widget.pictureInfo.from;
    final cartoonId = widget.pictureInfo.cartoonId;
    final entry = ExternalReaderMediaRegistry.instance.lookup(from, cartoonId);
    var thumbUrl =
        (widget.pictureInfo.extern['thumbnailUrl'] as String?)?.trim() ?? '';
    if (thumbUrl.isEmpty && widget.index == 0) {
      thumbUrl = entry?.coverUrl?.trim() ?? '';
    }
    final hasCacheOnlyResolver = entry?.thumbnailFileResolver != null;
    if (!hasCacheOnlyResolver &&
        (thumbUrl.isEmpty || thumbUrl == widget.pictureInfo.url.trim())) {
      return;
    }
    final gen = ++_thumbnailResolveGen;
    unawaited(
      ExternalReaderMediaResolver.tryResolveCachedThumbnail(
        url: thumbUrl,
        source: from,
        comicId: cartoonId,
      ).then((path) {
        if (!mounted || gen != _thumbnailResolveGen || path == null) return;
        setState(() => _thumbnailLocalPath = path);
      }),
    );
  }

  /// 落位之后把这一页交给放大镜。**不在 build 里直接报**：
  /// `reportPage` 会 notifyListeners，而子树里的放大镜层正听着这个通知。
  void _scheduleMagnifierReport() {
    if (_magnifierReportScheduled) return;
    if (ReaderMagnifierScope.maybeOf(context) == null) return;
    _magnifierReportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _magnifierReportScheduled = false;
      if (!mounted) return;
      _reportMagnifierPage();
    });
  }

  void _reportMagnifierPage() {
    final source = ReaderMagnifierScope.maybeOf(context);
    final box =
        _magnifierBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (source == null || box == null || !box.hasSize) return;
    var rect = box.localToGlobal(Offset.zero) & box.size;
    if (rect.width <= 0 || rect.height <= 0) return;
    final uv = widget.slice.uvRect;
    final trim =
        context.readEffectiveReadSetting().autoTrimPageMargins &&
            !widget.slice.isHalf
        ? context.read<ImageSizeCubit>().trimLayout.rectFor(
            cacheIndex,
            AutoTrimSettings.options.value.cacheKey,
          )
        : null;
    final intrinsic = context.read<ImageSizeCubit>().state.getIntrinsic(
      cacheIndex,
    );
    if (intrinsic != null && intrinsic.width > 0 && intrinsic.height > 0) {
      final visibleUv = trim ?? Rect.fromLTRB(uv[0], uv[1], uv[2], uv[3]);
      final content = Size(
        intrinsic.width * visibleUv.width,
        intrinsic.height * visibleUv.height,
      );
      final fitted = applyBoxFit(BoxFit.contain, content, box.size).destination;
      rect = Alignment.center.inscribe(fitted, rect);
    }
    source.reportPage(
      pageIdentity: _magnifierPageIdentity(),
      globalPageRect: rect,
      // 横长页拆成两半时这一格只是位图的左（或右）半边：不带上这一块，
      // 放大镜会在半页上取到整页中间。
      bitmapUvSubRect: trim ?? Rect.fromLTRB(uv[0], uv[1], uv[2], uv[3]),
      requestImage: _requestMagnifierImage,
      rotationDegrees: _magnifierRotationDegrees(),
    );
  }

  /// 页身份：章 + 稳定尺寸下标 + 半页。
  ///
  /// 用 `cacheIndex` 而不是 `widget.index`：前者跨卷/跨章偏移下仍指向同一页，
  /// 放大镜才不会在翻页动画里把同一张图解两遍。
  Object _magnifierPageIdentity() =>
      '${widget.pictureInfo.cartoonId}|${widget.pictureInfo.chapterId}'
      '|$cacheIndex|${widget.slice.name}|${_magnifierFilePath ?? 'local'}';

  int _magnifierRotationDegrees() {
    final presentation = context.read<ReaderPresentationCubit>().state;
    if (presentation.autoRotation == ReaderAutoRotation.none) {
      return presentation.rotation;
    }
    // 自动旋转是按**页面自身**的横竖判的，尺寸还不知道时无从判起 ——
    // 那种情况下先只算手动旋转，而不是猜一个角度把画面转歪。
    final intrinsic = context.read<ImageSizeCubit>().state.getIntrinsic(
      cacheIndex,
    );
    if (intrinsic == null) return presentation.rotation;
    return effectiveReaderRotation(
      presentation.rotation,
      presentation.autoRotation,
      intrinsic,
    );
  }

  Future<ui.Image?> _requestMagnifierImage() async {
    final path = _magnifierFilePath;
    if (path != null) {
      final file = File(path);
      if (!await file.exists()) return null;
      return decodeReaderLoupeImage(await file.readAsBytes());
    }
    final source = LocalReadSession.instance.currentSource;
    if (source == null) return null;
    final localIndex =
        widget.pictureInfo.extern['localIndex'] as int? ?? widget.index;
    final bytes = await source.getPageBytes(localIndex);
    if (bytes == null) return null;
    return decodeReaderLoupeImage(bytes);
  }

  /// 本地视频页。
  ///
  /// 走的是**另一条渲染路**：静态图页是「Rust 解像素 → GPU 纹理」，
  /// 视频页是「libmpv 解帧 → media_kit 注册的 textureId」。两者共用页序与
  /// 翻页，但不共用解码 —— 所以在这里提前分叉，不进下面的 GPU 分支。
  Widget _buildLocalVideoPage() {
    final source = LocalReadSession.instance.currentSource;
    if (source == null) {
      return const ColoredBox(color: Colors.black);
    }
    final int localIndex =
        widget.pictureInfo.extern['localIndex'] as int? ?? widget.index;
    final String entryName =
        widget.pictureInfo.extern['videoEntryName'] as String? ??
        widget.pictureInfo.path;
    final siblings =
        (widget.pictureInfo.extern['videoSiblings'] as List<Object?>?)
            ?.map((e) => '$e')
            .toList(growable: false) ??
        const <String>[];
    final sizeBytes = (widget.pictureInfo.extern['videoSize'] as int?) ?? 0;
    // 「当前页」的判据与 GPU 那条路同源：用 localIndex 比 currentSlot。
    // 双页模式下一个槽位会同时挂两页，两页都开播放器就是两条音频；
    // 非当前页只解码不发声，与纹理独占 Owner 是同一个约束的两种表现。
    final bool isActive =
        widget.slotIsCurrent ??
        context.select((ReaderCubit c) => c.state.currentSlot == localIndex);

    final videoNavigation = RossiReaderVideoNavigation.of(context);
    final videoPages = source.pages
        .where((page) => isVideoName(page.name))
        .toList();
    final playlist = [
      for (final page in videoPages)
        MediaPlaylistItem(
          id: '${source.path}:${page.index}',
          title: page.name,
          source: source.path,
        ),
    ];

    return FutureBuilder<VideoSettings>(
      future: _videoSettingsLoadFuture,
      builder: (context, snapshot) => ValueListenableBuilder<VideoSettings>(
        valueListenable: VideoSettingsStore.current,
        builder: (context, currentSettings, _) {
          final settings = snapshot.connectionState == ConnectionState.done
              ? currentSettings
              : (snapshot.data ?? currentSettings);
          return VideoPageSurface(
            key: ValueKey('${widget.pictureInfo.path}-$localIndex'),
            target: VideoPageTarget(
              sourcePath: source.path,
              entryName: entryName,
              pageIndex: localIndex,
              sizeBytes: sizeBytes,
              siblingEntryNames: siblings,
              progressKey: videoProgressKey(
                comicId: widget.pictureInfo.cartoonId,
                chapterId: widget.pictureInfo.chapterId,
                pageIndex: localIndex,
              ),
              resolveDirectPath: () => source.getPageFilePath(localIndex),
              readBytes: () => source.getPageBytes(localIndex),
            ),
            labels: videoLabels(),
            active: isActive,
            settings: VideoPageSettings(
              autoplay: settings.autoPlay,
              controlsPinned: settings.controlsPinned,
              hardwareDecode: settings.hardwareDecode,
              minRate: settings.minRate,
              maxRate: settings.maxRate,
              rateStep: settings.rateStep,
              autoHideMilliseconds: settings.autoHideMilliseconds,
              volumePercent: settings.volumePercent,
              deinterlace: settings.deinterlace,
              subtitleStyle: settings.subtitleStyle,
              playerBackend: settings.playerBackend,
            ),
            playlist: playlist,
            currentPlaylistIndex: videoPages.indexWhere(
              (page) => page.index == localIndex,
            ),
            onPlaylistItemRequested: videoNavigation == null
                ? null
                : (index, _) =>
                      videoNavigation.openLocalPage(videoPages[index].index),
            onFullscreen:
                ReaderFullscreenScope.maybeOf(context)?.onToggleFullscreen ??
                videoNavigation?.toggleFullscreen,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    CurrentPageImageInfo.instance.clear(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final readSetting = context.watchEffectiveReadSetting();
    final brightness = Theme.of(context).brightness;
    final backgroundColor = readSetting.resolveReaderBackgroundColor(
      brightness,
    );
    final foregroundColor = readSetting.resolveReaderForegroundColor(
      brightness,
    );

    // 本地漫画 GPU 呈现管线直通
    final bool isLocalGpu = widget.pictureInfo.extern['isLocalGpu'] == true;
    if (widget.pictureInfo.extern['isVideo'] == true && isLocalGpu) {
      return _buildLocalVideoPage();
    }
    if (isLocalGpu) {
      final int localIndex =
          widget.pictureInfo.extern['localIndex'] as int? ?? widget.index;
      final session = LocalReadSession.instance;
      final source = session.currentSource;
      final presenter = session.getOrCreatePresenter();
      if (source != null) {
        CurrentPageImageInfo.instance.reportLocalAfterFrame(
          this,
          source,
          localIndex,
          () =>
              mounted &&
              identical(LocalReadSession.instance.currentSource, source) &&
              (widget.pictureInfo.extern['localIndex'] as int? ??
                      widget.index) ==
                  localIndex &&
              (widget.slotIsCurrent ??
                  localIndex == context.read<ReaderCubit>().state.currentSlot),
          trimLayout: context.read<ImageSizeCubit>().trimLayout,
          trimIndex: cacheIndex,
          trimEnabled: readSetting.autoTrimPageMargins,
          halfPage: widget.slice.isHalf,
          presenter: presenter,
        );
      }

      // ── 独占 Owner 机制（对齐 mimageviewer NavigationSequence）──
      // GPU 外部纹理同一时刻只能对应一张画面。PageView 翻页滑动时，
      // 上一页与下一页会同时挂载。如果它们都向唯一的 presenter 发 present，
      // 就会在单个 CVPixelBuffer 上交替覆写（Ping-Pong 拔河），表现为
      // 红黄色块闪烁。解决方案：只有当前页挂 ImageSurface 驱动 GPU 上屏。
      //
      // 判「当前页」必须用 localIndex（真正要显示的那一页），不能用 widget.index：
      // 两者在卷/章偏移下会不同，拿 widget.index 比会把当前页判成非当前页，
      // 结果是**谁都不上屏** —— 一片空白，而且看起来像“GPU 瘫了”。
      final bool isActiveSlot =
          widget.slotIsCurrent ??
          context.select((ReaderCubit c) => c.state.currentSlot == localIndex);

      // 本地页没有磁盘可抄，取样走字节那一条；路径那一位必须清掉，
      // 否则同一个 State 复用时会拿着上一页的文件路径去解字节。
      _magnifierFilePath = null;
      if (isActiveSlot && readSetting.magnifierEnabled) {
        _scheduleMagnifierReport();
      }

      // 不再写死 context.screenWidth，继承父容器传入的约束（contentWidth），
      // 消除 RenderFlex overflowed 导致的红黄条纹色块。
      //
      // ── 谁画什么：翻页那两半都得有画面 ──
      //
      // 共享纹理只有一张，而且它归**当前页**用。滑动期间旧页与新页谁都不是
      // 当前页，两边都只能画**自己那份位图** —— 所以每个槽位都挂 `ImageSurface`：
      // 当前页那个额外负责推上屏（`drivesPresentation`），邻页那个只画自己。
      //
      // 老做法是让非当前页画一个 `fontSize: 150` 的页码占位。那是「还没有像素」
      // 的显示，而现在邻页本来就有像素（它自己在解），没理由再顶一个大数字，
      // 翻页时也不该先看到号码再看图。
      //
      // 非当前页**仍然要提前把这一页解好**：改成只让当前页上屏之后，
      // 「邻页顺手把下一页解出来」的副作用一起没了，翻页就要现场等 400–500 ms。
      // 所以除了邻页自己解那张预览位图，还要补一个**只预取、不上屏**的入口
      // （`NeighborPagePrefetch`），让 native 侧把这一页的渲染帧也提前备好。
      //
      // 但"提前解"还不够，它得**在用户翻过去之前解完**。连翻时纹理那条路来不及：
      // 预取准入（`decide_prefetch_allowed`）在每次翻页后 100 ms 内一律拦住预取，
      // 而一次 `prepare` 本身要 200–300 ms —— 于是每一页都成了"新图"，
      // 翻过去现场解码，那一瞬两条路同时没料，透出阅读底色（也就是"黑一下"）。
      // 位图这条是唯一不占那条串行队列的兜底，所以它的**到达时间**才是关键：
      // 邻页按 `bitmapWidthScale` 缩小了解（见 `kNeighborBitmapWidthScale`），
      // 先让那一半有像素，清晰度交给紧跟着的纹理帧。
      final bool swipePreview = readSetting.swipePreviewEnabled;
      final Widget staticRoute =
          source != null && GpuPresentController.isPlatformSupported
          ? Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (isActiveSlot || swipePreview)
                  ImageSurface(
                    source: source,
                    index: localIndex,
                    // 半页的裁剪在 `ImageSurface` 里做（它自己那两条子路都要裁）。
                    slice: widget.slice,
                    presenter: presenter,
                    ambientEnabled: readSetting.readerAmbientEnabled,
                    // 非破坏式裁边：只改可见区域，像素不动（检测在 Rust 侧）。
                    autoTrimMargins: readSetting.autoTrimPageMargins,
                    onTrimResolved: (rect) {
                      context.read<ImageSizeCubit>().trimLayout.report(
                        cacheIndex,
                        AutoTrimSettings.options.value.cacheKey,
                        rect,
                      );
                      _scheduleMagnifierReport();
                    },
                    // 条漫（列模式）的上下边可能就是连续画面的接缝，只裁左右。
                    verticalScroll: isColumn,
                    // 只有当前页推共享纹理：两个 slot 都推就是 Ping-Pong 拔河
                    // （同一张纹理被交替覆写）—— 那就是红黄闪的成因。
                    drivesPresentation: isActiveSlot,
                    // 关掉「翻页预览」即退回老行为：上屏成功就释放位图。
                    holdOwnBitmap: swipePreview,
                    // 邻页那份位图是**翻页滑动那两半**的画面，它必须在用户翻过去的
                    // 那一瞬间就位 —— 等一次 300–400 ms 的全宽解码等于没修。按
                    // [kNeighborBitmapWidthScale] 缩小，先有像素，再让纹理帧换成全清。
                    // 当前页那份是留给自己**退场**时画的，要清晰，不给系数。
                    bitmapWidthScale: isActiveSlot
                        ? 1.0
                        : kNeighborBitmapWidthScale,
                    onIntrinsicSize: (size) => context
                        .read<ImageSizeCubit>()
                        .updateIntrinsicSize(cacheIndex, size),
                  )
                else
                  placeholder(
                    backgroundColor: backgroundColor,
                    foregroundColor: foregroundColor,
                  ),
                if (!isActiveSlot)
                  NeighborPagePrefetch(
                    source: source,
                    index: localIndex,
                    presenter: presenter,
                  ),
              ],
            )
          : placeholder(
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
            );

      // 动图页在**上面那条路之外**：那条路是「Rust 解成一帧 → 上屏」，
      // 动图走到那里不会报错，只会安静地变成一张不会动的图。
      // 判定没回来之前先照常画 staticRoute，所以这里没有黑屏空窗。
      return Container(
        key: _magnifierBoxKey,
        color: readSetting.readerAmbientEnabled
            ? Colors.transparent
            : backgroundColor,
        child: source == null
            ? staticRoute
            : AnimatedLocalPage(
                source: source,
                index: localIndex,
                isColumn: isColumn,
                imageAlignment: widget.imageAlignment,
                paintSize: widget.paintSize,
                onIntrinsicSize: (size) => context
                    .read<ImageSizeCubit>()
                    .updateIntrinsicSize(cacheIndex, size),
                child: staticRoute,
              ),
      );
    }

    final pictureInfoTemp = widget.pictureInfo.copyWith(
      pictureType: PictureType.page,
    );

    return BlocProvider(
      create: (context) => PictureBloc()..add(GetPicture(pictureInfoTemp)),
      child: SizedBox(
        key: _magnifierBoxKey,
        // 呈现层给了尺寸就照它，别再写死 screenWidth —— 侧边留白开着时
        // screenWidth 比父容器给的 contentWidth 宽，那是一条溢出红条。
        width: widget.paintSize?.width ?? MediaQuery.sizeOf(context).width,
        height: widget.paintSize?.height,
        child: BlocBuilder<PictureBloc, PictureLoadState>(
          builder: (context, state) {
            final thumbPath = _thumbnailLocalPath;
            final hasThumb = thumbPath != null && thumbPath.isNotEmpty;
            Widget buildThumbUnderlay({required bool loading}) => Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: readSetting.readerAmbientEnabled
                      ? Colors.transparent
                      : backgroundColor,
                  child: Image.file(
                    File(thumbPath!),
                    key: const ValueKey('rossi_reader_thumbnail_underlay'),
                    fit: BoxFit.contain,
                    alignment: widget.imageAlignment,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => placeholder(
                      backgroundColor: backgroundColor,
                      foregroundColor: foregroundColor,
                    ),
                  ),
                ),
                if (loading)
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const SizedBox(
                        width: 24,
                        height: 24,
                        child: M3ELoadingIndicator(
                          size: 24,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            );
            switch (state.status) {
              case PictureLoadStatus.initial:
                if (hasThumb) return buildThumbUnderlay(loading: true);
                return placeholder(
                  backgroundColor: backgroundColor,
                  foregroundColor: foregroundColor,
                );
              case PictureLoadStatus.success:
                final resolvedPath = state.imagePath!;
                final resolvedUri = Uri.tryParse(resolvedPath);
                final isAnimatedOrVideo =
                    isVideoName(resolvedPath) ||
                    resolvedUri?.queryParameters['venire_media'] == 'video' ||
                    widget.pictureInfo.extern['isVideo'] == true ||
                    _isAnimatedPicture(resolvedPath);
                final resolved = _buildResolvedPage(
                  context,
                  resolvedPath,
                  backgroundColor: backgroundColor,
                );
                if (!hasThumb || isAnimatedOrVideo || resolvedPath == thumbPath) {
                  return resolved;
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [buildThumbUnderlay(loading: false), resolved],
                );
              case PictureLoadStatus.failure:
                if (state.result.toString().contains('404')) {
                  return Image.asset(VenireAssets.error404, fit: BoxFit.fill);
                } else {
                  return Container(
                    color: backgroundColor,
                    child: InkWell(
                      onTap: () {
                        context.read<PictureBloc>().add(
                          GetPicture(widget.pictureInfo),
                        );
                      },
                      child: Center(
                        child: Text(
                          t.reader.imageLoadFailedRetry(
                            error: state.result.toString(),
                          ),
                          style: TextStyle(
                            fontSize: 20,
                            color: foregroundColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  );
                }
            }
          },
        ),
      ),
    );
  }

  void _reportImageInfoForPath(String path, {String? originalPath}) {
    CurrentPageImageInfo.instance.reportFileAfterFrame(
      this,
      path,
      () =>
          mounted &&
          (widget.slotIsCurrent ??
              widget.index == context.read<ReaderCubit>().state.currentSlot),
      originalPath: originalPath,
      trimLayout: context.read<ImageSizeCubit>().trimLayout,
      trimIndex: cacheIndex,
      trimEnabled: context.readEffectiveReadSetting().autoTrimPageMargins,
      halfPage: widget.slice.isHalf,
      bookKey: RealSrBookScope.keyFor(
        from: widget.pictureInfo.from,
        comicId: widget.pictureInfo.cartoonId,
      ),
    );
  }

  /// 已经解析到磁盘路径的那一页要画**哪张**图。
  ///
  /// # 为什么译文轨要挂在显示端，而不是自己去找图
  ///
  /// 在线这一路没有 GPU 呈现器，「第 N 页换成另一个文件」这件事只能发生在
  /// `ImageDisplay` 拿到的那个路径上。而这一页真正在磁盘上是谁，只有这里知道
  /// —— `PictureBloc` 才解析完，可能是下载记录里的文件、也可能是刚下好的缓存文件。
  /// 所以这个分支同时干两件事：把原图路径交给译文轨（那是 OCR 的输入），
  /// 再把译文轨认定的那个路径交回给界面（没认领时它就是原图）。
  ///
  /// # 为什么非当前页也要参与
  ///
  /// 预取与邻页同样会走到这里。让它们上报路径没有副作用（只是记一份路径），
  /// 却省掉「翻过去才发现没有输入」的那一次重下；而覆盖只按槽位查，
  /// 邻页没被认领过就拿回原图。
  /// 在线/外部/共享下载视频页（含 Pixiv Ugoira MP4 与外站 MP4/WebM 视频）。
  Widget _buildResolvedVideoPage(BuildContext context, String videoPath) {
    final bool isActive =
        widget.slotIsCurrent ??
        context.select((ReaderCubit c) => c.state.currentSlot == widget.index);
    // 在线视频页拿到的可能是一条 signed URL（带 query），按 URL path 取文件名；
    // 请求头必须沿用外部来源登记的那一组，否则图床会 403。
    final uri = Uri.tryParse(videoPath);
    final isNetwork =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final entryName = isNetwork
        ? (uri.pathSegments.isNotEmpty
              ? uri.pathSegments.last
              : widget.pictureInfo.path)
        : file_path.basename(videoPath);
    final externalEntry = ExternalReaderMediaRegistry.instance.lookup(
      widget.pictureInfo.from,
      widget.pictureInfo.cartoonId,
    );
    final headers = externalEntry?.headers ?? const <String, String>{};
    final sizeBytes = () {
      try {
        return File(videoPath).lengthSync();
      } catch (_) {
        return 0;
      }
    }();
    if (!isNetwork && sizeBytes == 0 && !File(videoPath).existsSync()) {
      debugPrint(
        '[RossiReader] unresolved non-network video path: '
        'from=${widget.pictureInfo.from} comicId=${widget.pictureInfo.cartoonId} '
        'path=$videoPath',
      );
    }
    final Widget surface = FutureBuilder<VideoSettings>(
      future: _videoSettingsLoadFuture,
      builder: (context, snapshot) => ValueListenableBuilder<VideoSettings>(
        valueListenable: VideoSettingsStore.current,
        builder: (context, currentSettings, _) {
          final settings = snapshot.connectionState == ConnectionState.done
              ? currentSettings
              : (snapshot.data ?? currentSettings);
          return VideoPageSurface(
            key: ValueKey('resolved-video-$videoPath-${widget.index}'),
            target: VideoPageTarget(
              sourcePath: videoPath,
              entryName: entryName,
              pageIndex: widget.index,
              sizeBytes: sizeBytes,
              headers: headers,
              resolveHeaders: externalEntry?.mediaHeadersResolver == null
                  ? null
                  : externalEntry!.resolveHeadersFor,
              allowCollectionCookies:
                  externalEntry?.mediaHeadersResolver == null,
              progressKey: videoProgressKey(
                comicId: widget.pictureInfo.cartoonId,
                chapterId: widget.pictureInfo.chapterId,
                pageIndex: widget.index,
              ),
              resolveDirectPath: () async => videoPath,
              readBytes: () async {
                final file = File(videoPath);
                return await file.exists() ? await file.readAsBytes() : null;
              },
            ),
            labels: videoLabels(),
            active: isActive,
            playbackHandoff: widget.index == externalEntry?.initialPage
                ? externalEntry?.playbackHandoff
                : null,
            settings: VideoPageSettings(
              autoplay: settings.autoPlay,
              controlsPinned: settings.controlsPinned,
              hardwareDecode: settings.hardwareDecode,
              minRate: settings.minRate,
              maxRate: settings.maxRate,
              rateStep: settings.rateStep,
              autoHideMilliseconds: settings.autoHideMilliseconds,
              volumePercent: settings.volumePercent,
              deinterlace: settings.deinterlace,
              subtitleStyle: settings.subtitleStyle,
              playerBackend: settings.playerBackend,
            ),
            onFullscreen:
                ReaderFullscreenScope.maybeOf(context)?.onToggleFullscreen ??
                RossiReaderVideoNavigation.of(context)?.toggleFullscreen,
          );
        },
      ),
    );
    final playbackSurface = externalEntry?.playbackSurface;
    final routedSurface =
        playbackSurface != null &&
            playbackSurface.isAvailable &&
            playbackSurface.mediaIdentity == videoPath
        ? VideoSurfacePortalSlot(controller: playbackSurface, fallback: surface)
        : surface;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedHeight) return routedSurface;
        final fallbackHeight = (MediaQuery.sizeOf(context).height * 0.72).clamp(
          240.0,
          720.0,
        );
        return SizedBox(height: fallbackHeight, child: routedSurface);
      },
    );
  }

  Widget _buildResolvedPage(
    BuildContext context,
    String resolvedPath, {
    required Color backgroundColor,
  }) {
    final sourceUri = Uri.tryParse(widget.pictureInfo.url);
    final resolvedUri = Uri.tryParse(resolvedPath);
    if (isVideoName(resolvedPath) ||
        sourceUri?.queryParameters['venire_media'] == 'video' ||
        resolvedUri?.queryParameters['venire_media'] == 'video' ||
        widget.pictureInfo.extern['isVideo'] == true) {
      return _buildResolvedVideoPage(context, resolvedPath);
    }
    final scope = onlineTranslatedPageScope(widget.pictureInfo);
    if (scope == null) {
      return _enhancePage(context, resolvedPath, backgroundColor);
    }
    final track = OnlineTranslatedPageTrack.instance;
    return ListenableBuilder(
      // 译文被认领 / 摘掉时要当场换画面。这条 listen 同时是「画面真的换了」
      // 那个证据的来源：[OnlineTranslatedPageTrack.displayPathFor] 会记下
      // 这一帧实际拿去画的路径，控制器注入完就是回这里核对。
      listenable: track,
      builder: (context, _) {
        final path = track.displayPathFor(
          scope: scope,
          index: widget.index,
          sourcePath: resolvedPath,
        );
        return _enhancePage(context, path, backgroundColor);
      },
    );
  }

  bool _isAnimatedPicture(String resolvedPath) {
    if (widget.pictureInfo.extern['isAnimated'] == true) return true;
    if (widget.pictureInfo.url.toLowerCase().startsWith('ptilo-ugoira://')) {
      return true;
    }
    return animatedByExtensionName(resolvedPath) ||
        animatedByExtensionName(widget.pictureInfo.path);
  }

  Widget _enhancePage(
    BuildContext context,
    String path,
    Color backgroundColor,
  ) {
    final animated = _isAnimatedPicture(path);
    return EnhancedOnlinePage(
      sourcePath: path,
      isAnimated: animated,
      bookKey: RealSrBookScope.keyFor(
        from: widget.pictureInfo.from,
        comicId: widget.pictureInfo.cartoonId,
      ),
      builder: (context, displayed) {
        _reportImageInfoForPath(displayed, originalPath: path);
        return _paintPage(
          context,
          displayed,
          backgroundColor,
          originalPath: path,
          isAnimated: animated,
        );
      },
    );
  }

  Widget _paintPage(
    BuildContext context,
    String imagePath,
    Color backgroundColor, {
    String? originalPath,
    bool isAnimated = false,
  }) {
    if (context.readEffectiveReadSetting().readerAmbientEnabled) {
      unawaited(ReaderAmbientImageSampler.sampleFile(imagePath));
    }
    // 到这一步才知道「这一页实际上是磁盘上的哪个文件」——译文被认领时
    // 那是成品页而不是原图，放大镜要的也正是画面这一格现在用的那一份。
    _magnifierFilePath = imagePath;
    if (context.readEffectiveReadSetting().magnifierEnabled &&
        (widget.slotIsCurrent ??
            (widget.index == context.read<ReaderCubit>().state.currentSlot))) {
      _scheduleMagnifierReport();
    }
    return GestureDetector(
      onLongPress: () => showReaderImageContextMenu(
        context,
        imagePath: imagePath,
        originalPath: originalPath,
        source: widget.pictureInfo.from,
        comicId: widget.pictureInfo.cartoonId,
      ),
      child: Container(
        color: context.readEffectiveReadSetting().readerAmbientEnabled
            ? Colors.transparent
            : backgroundColor,
        child: ImageDisplay(
          imagePath: imagePath,
          isColumn: isColumn,
          pageSlotIndex: widget.index,
          sizeCacheIndex: cacheIndex,
          imageAlignment: widget.imageAlignment,
          paintSize: widget.paintSize,
          // 这条路没有着色器，半页只能由 `ImageDisplay` 自己裁。
          // 成品页与原图同像素尺寸，所以这一刀对它同样成立。
          slice: widget.slice,
          isAnimated: isAnimated,
          fadeIn: _thumbnailLocalPath != null && _thumbnailLocalPath != imagePath && !isAnimated,
          onTrimResolved: (_) => _scheduleMagnifierReport(),
        ),
      ),
    );
  }

  Widget placeholder({
    required Color backgroundColor,
    required Color foregroundColor,
  }) => Container(
    color: backgroundColor,
    child: Center(
      child: Text(
        displayIndex.toString(),
        style: TextStyle(
          fontFamily: VenireAssets.fontFamilyPacifico,
          color: foregroundColor,
          fontSize: 150,
        ),
      ),
    ),
  );
}
