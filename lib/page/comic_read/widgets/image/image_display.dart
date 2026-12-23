import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/image_header_size.dart';
import 'package:zephyr/page/comic_read/model/page_split.dart';
import 'package:zephyr/page/comic_read/model/page_trim.dart';
import 'package:zephyr/page/setting/real_sr/service/upscaled_image_cache.dart';
import 'package:zephyr/reader/animated_frame_controller.dart';
import 'package:zephyr/reader/margin_fit_cache.dart';
import 'package:zephyr/reader/auto_trim_settings.dart';
import 'package:zephyr/reader/page_animation.dart';
import 'package:zephyr/reader/page_trim_transform.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3ELoadingIndicator;

/// 同一路径被超分覆盖后，用文件版本号让 ResizeImage 走新的缓存键。
class _RevisionFileImage extends FileImage {
  _RevisionFileImage(File file, this.revision) : super(file);

  final int revision;

  @override
  bool operator ==(Object other) =>
      other is _RevisionFileImage &&
      other.revision == revision &&
      super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, revision);
}

class ImageDisplay extends StatefulWidget {
  final String imagePath;
  final bool isColumn;
  final int pageSlotIndex;
  final int sizeCacheIndex;
  final Alignment imageAlignment;

  /// 顶栏缩放/旋转面板算出来的**这一页该画多大**（未旋转的图片自身尺寸）。
  ///
  /// null = 还没有可信尺寸（图片没解出来 / 呈现层没参与），退回改造前的铺排：
  /// 给满宽度、让 `Image` 自己 contain。第一帧因此与今天完全一致。
  final Size? paintSize;

  /// 横长页被拆成两格时，这一格只画原图的**哪一半**（[PageSlice.full] = 整页）。
  ///
  /// 裁剪必须发生在这一层：`ImageSurface` 那条路有纹理/着色器可以只取半幅 UV，
  /// 这条网络/已下载文件的路**没有着色器**，`Image` 自己没有任何办法只画一半 ——
  /// 不在这里裁，整幅横图就会被塞进半格里（等比缩到一半宽，字小到读不了）。
  final PageSlice slice;
  final void Function(Rect?)? onTrimResolved;
  /// 外部页由缩略图切换至原图时开启平滑交叉淡入，消除闪烁。
  final bool fadeIn;

  /// 显式动图标记（如 Pixiv Ugoira 或无后缀缓存的 GIF），避免被 ResizeImage 拍平为静帧。
  final bool isAnimated;

  const ImageDisplay({
    super.key,
    required this.imagePath,
    required this.isColumn,
    required this.pageSlotIndex,
    required this.sizeCacheIndex,
    this.imageAlignment = Alignment.center,
    this.paintSize,
    this.slice = PageSlice.full,
    this.onTrimResolved,
    this.fadeIn = false,
    this.isAnimated = false,
  });

  @override
  State<ImageDisplay> createState() => _ImageDisplayState();
}

class _ImageDisplayState extends State<ImageDisplay> {
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;
  Timer? _einkDelayTimer;
  StreamSubscription<String>? _replacementSubscription;
  int _imageRevision = 0;
  int _trimRequestRevision = -1;
  int _trimResolvedRevision = -1;
  Rect? _trimRect;

  double? _rawWidth;
  double? _rawHeight;
  double? _lastReportedWidth;
  bool _einkDelayFinished = true;
  bool _wasRowActive = false;
  bool _upgradedToOriginal = false;

  bool get isColumn => widget.isColumn;
  bool get _isAnimatedImage =>
      widget.isAnimated || animatedByExtensionName(widget.imagePath);

  void _syncAnimatedFrameSession() {
    if (_isAnimatedImage) {
      unawaited(
        ReaderAnimatedFrameController.instance.attachFile(
          owner: this,
          filePath: widget.imagePath,
        ),
      );
    } else {
      ReaderAnimatedFrameController.instance.detach(this);
    }
  }

  @override
  void initState() {
    super.initState();
    _replacementSubscription = UpscaledImageCache.replacements.listen(
      _onImageReplaced,
    );
    AutoTrimSettings.options.addListener(_onTrimOptionsChanged);
    unawaited(AutoTrimSettings.load());
    _resolveImageMeta();
    _syncAnimatedFrameSession();
    _startEinkDelayIfNeeded(context.readEffectiveReadSetting());
  }

  @override
  void didUpdateWidget(covariant ImageDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isColumn != oldWidget.isColumn ||
        widget.imagePath != oldWidget.imagePath ||
        widget.isAnimated != oldWidget.isAnimated) {
      _stopListening();
      _imageRevision++;
      _rawWidth = null;
      _rawHeight = null;
      _lastReportedWidth = null;
      _trimRect = null;
      _trimRequestRevision = -1;
      _upgradedToOriginal = false;
      _resolveImageMeta();
      _syncAnimatedFrameSession();
    }

    if (widget.isColumn) {
      _einkDelayTimer?.cancel();
      _einkDelayFinished = true;
      _wasRowActive = false;
      return;
    }

    _startEinkDelayIfNeeded(context.readEffectiveReadSetting());
  }

  void _startEinkDelayIfNeeded(ReadSettingState readSetting) {
    if (isColumn) {
      _einkDelayTimer?.cancel();
      _einkDelayFinished = true;
      return;
    }

    if (!readSetting.einkOptimization) {
      _einkDelayTimer?.cancel();
      _einkDelayFinished = true;
      return;
    }

    _einkDelayTimer?.cancel();
    _einkDelayFinished = false;
    final delayMs = readSetting.einkDelayMs.clamp(50, 500);
    _einkDelayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      setState(() {
        _einkDelayFinished = true;
      });
    });
  }

  void _onTrimOptionsChanged() {
    if (!mounted) return;
    setState(() {
      _imageRevision++;
      _trimRect = null;
      _trimRequestRevision = -1;
    });
    if (!context.readEffectiveReadSetting().autoTrimPageMargins) return;
    // 上面把 revision 推了一位，旧 revision 上算出的原始尺寸已经作废：
    // 尺寸探测还没回来时直接去裁只会在 `_rawWidth == null` 上空跑一次，
    // 于是这一页永远拿不到矩形。先按新 revision 重新探尺寸。
    if (_rawWidth == null || _rawHeight == null) {
      _resolveImageMeta();
      return;
    }
    unawaited(_detectTrim());
  }

  void _onImageReplaced(String path) {
    if (!mounted || path != widget.imagePath) return;

    _stopListening();
    setState(() {
      _rawWidth = null;
      _rawHeight = null;
      _imageRevision++;
      _trimRect = null;
      _trimRequestRevision = -1;
    });
    _resolveImageMeta();
  }

  void _resolveImageMeta() {
    final revision = _imageRevision;
    // 同页原图切换到增强图时，旧矩形尚未应用于新文件，预览也必须显示待检测。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _imageRevision == revision &&
          _trimResolvedRevision != revision) {
        context.read<ImageSizeCubit>().trimLayout.invalidate(
          widget.sizeCacheIndex,
        );
      }
    });
    unawaited(_resolveImageSizeFromHeader(revision));
  }

  /// 上游的文件头探测保留原始像素尺寸，供 Rossi 裁边和原始大小布局共用。
  Future<void> _resolveImageSizeFromHeader(int revision) async {
    final path = widget.imagePath;
    final size = await readImageHeaderSize(path);
    if (!mounted || revision != _imageRevision || path != widget.imagePath)
      return;
    if (size != null && size.width > 0 && size.height > 0) {
      _reportIntrinsicSize(size);
      return;
    }
    _resolveImageSizeByDecoding(revision);
  }

  void _reportIntrinsicSize(Size size) {
    _rawWidth = size.width;
    _rawHeight = size.height;
    context.read<ImageSizeCubit>().updateIntrinsicSize(
      widget.sizeCacheIndex,
      size,
    );
    if (context.readEffectiveReadSetting().autoTrimPageMargins) {
      unawaited(_detectTrim());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) _updateCubitSize(box.size.width);
    });
  }

  void _resolveImageSizeByDecoding(int revision) {
    final imageProvider = FileImage(File(widget.imagePath));
    final newStream = imageProvider.resolve(ImageConfiguration.empty);

    final newListener = ImageStreamListener(
      (ImageInfo imageInfo, bool synchronousCall) {
        try {
          if (!mounted || revision != _imageRevision) return;
          _reportIntrinsicSize(
            Size(
              imageInfo.image.width.toDouble(),
              imageInfo.image.height.toDouble(),
            ),
          );
        } finally {
          imageInfo.dispose();
        }
      },
      onError: (exception, stackTrace) {
        logger.e('Failed to resolve image size: $exception');
      },
    );

    _imageStream = newStream;
    _imageListener = newListener;
    newStream.addListener(newListener);
  }

  void _updateCubitSize(double actualWidth) {
    if (_rawWidth == null ||
        _rawHeight == null ||
        _rawWidth == 0 ||
        actualWidth <= 0)
      return;

    final index = widget.sizeCacheIndex;
    final cubit = context.read<ImageSizeCubit>();

    final double finalHeight = (_rawHeight! / _rawWidth!) * actualWidth;

    final currentCachedSize = cubit.getSize(index);

    if (!currentCachedSize.isCached ||
        (currentCachedSize.size.height - finalHeight).abs() > 0.5 ||
        (currentCachedSize.size.width - actualWidth).abs() > 0.5) {
      cubit.updateSize(index, Size(actualWidth, finalHeight));
    }
  }

  void _stopListening() {
    if (_imageStream != null && _imageListener != null) {
      _imageStream!.removeListener(_imageListener!);
    }
    _imageStream = null;
    _imageListener = null;
  }

  Future<void> _detectTrim() async {
    if (_isAnimatedImage ||
        widget.slice.isHalf ||
        _rawWidth == null ||
        _rawHeight == null ||
        _trimRequestRevision == _imageRevision) {
      return;
    }
    final path = widget.imagePath;
    final revision = _imageRevision;
    _trimRequestRevision = revision;
    ui.Codec? codec;
    ui.Image? image;
    try {
      final file = File(path);
      final stat = await file.stat();

      if (stat.type != FileSystemEntityType.file) return;
      final targetWidth =
          (1000 *
                  _rawWidth! /
                  (_rawWidth! > _rawHeight! ? _rawWidth! : _rawHeight!))
              .round()
              .clamp(1, 1000);
      codec = await ui.instantiateImageCodec(
        await file.readAsBytes(),
        targetWidth: targetWidth,
      );

      if (codec.frameCount != 1) return;
      image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);

      if (data == null) return;
      final detected = await MarginFitCache.instance.bboxForFile(
        path: path,
        revision: revision,
        byteLength: stat.size,
        modified: stat.modified,
        rgba: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        width: image.width,
        height: image.height,
      );

      if (!mounted || widget.imagePath != path || _imageRevision != revision) {
        return;
      }
      setState(() {
        _trimResolvedRevision = revision;
        _trimRect = trimRectForScroll(
          detected: detected,
          verticalScroll: widget.isColumn,
        );
      });
      final layout = context.read<ImageSizeCubit>().trimLayout;
      layout.report(
        widget.sizeCacheIndex,
        AutoTrimSettings.options.value.cacheKey,
        _trimRect,
      );
      widget.onTrimResolved?.call(_trimRect);
    } catch (error) {
      logger.w('Failed to detect page margins: $error');
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  @override
  void dispose() {
    ReaderAnimatedFrameController.instance.detach(this);
    AutoTrimSettings.options.removeListener(_onTrimOptionsChanged);
    _replacementSubscription?.cancel();
    _stopListening();
    _einkDelayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final readSetting = context.watchEffectiveReadSetting();
    if (readSetting.autoTrimPageMargins &&
        _rawWidth != null &&
        _trimRequestRevision != _imageRevision) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_detectTrim());
      });
    }
    final showStaticPlaceholder = context.select(
      (GlobalSettingCubit c) => c.state.eInkSetting.shouldRemoveLoadingSpinner,
    );
    final brightness = Theme.of(context).brightness;
    final backgroundColor = readSetting.resolveReaderBackgroundColor(
      brightness,
    );
    final foregroundColor = readSetting.resolveReaderForegroundColor(
      brightness,
    );
    final progressColor = foregroundColor.withValues(alpha: 0.3);
    final readMode = context.watchEffectiveReadMode();
    final currentPageIndex = context.select(
      (ReaderCubit c) => c.state.currentSlot,
    );
    final decodeMode = readSetting.imageDecodeMode;
    final isZoomed = context.select((ReaderCubit c) => c.state.isZoomed);
    final isZoomTarget = isColumn
        ? (currentPageIndex - widget.pageSlotIndex).abs() <= 1
        : currentPageIndex == widget.pageSlotIndex;

    if (decodeMode == ReaderImageDecodeMode.smart && isZoomed && isZoomTarget) {
      // 单页一旦在放大时切过原图，缩回时不立刻退回 ResizeImage，避免来回缩放闪烁/重复解码。
      _upgradedToOriginal = true;
    } else if (decodeMode != ReaderImageDecodeMode.smart) {
      _upgradedToOriginal = false;
    }

    final useOriginalResolution = switch (decodeMode) {
      ReaderImageDecodeMode.original => true,
      ReaderImageDecodeMode.screenFit => false,
      ReaderImageDecodeMode.smart => _upgradedToOriginal,
    };

    final canUseEinkMask =
        !isColumn && readMode != 0 && readSetting.einkOptimization;
    final isActiveRowImage =
        canUseEinkMask && currentPageIndex == widget.pageSlotIndex;

    if (canUseEinkMask && isActiveRowImage && !_wasRowActive) {
      _wasRowActive = true;
      _startEinkDelayIfNeeded(readSetting);
    } else if (!isActiveRowImage && _wasRowActive) {
      _wasRowActive = false;
    }

    if (!canUseEinkMask && !_einkDelayFinished) {
      _einkDelayTimer?.cancel();
      _einkDelayFinished = true;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // 呈现层给了明确尺寸就照它画；没给才退回「占满可用宽度」这一套老逻辑。
        final paintSize = widget.paintSize;
        final width = paintSize?.width ?? constraints.maxWidth;
        // ResizeImage 默认接收物理像素；DPR 在这里乘一次即可。
        // 原图分辨率模式下 cacheWidth 为 null，ResizeImage.resizeIfNeeded 直接返回原图 provider。
        final cacheWidth =
            !useOriginalResolution && width.isFinite && width >= 1
            ? (width * MediaQuery.devicePixelRatioOf(context)).ceil()
            : null;

        if (_rawWidth != null &&
            paintSize == null &&
            (_lastReportedWidth == null ||
                (_lastReportedWidth! - width).abs() > 0.5)) {
          _lastReportedWidth = width;
          // 有 paintSize 时**不**回写尺寸缓存：那时 width 是缩放后的显示尺寸，
          // 拖一下滑条就把宽高比缓存洗一遍，下一本书的首帧比例就错了。
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _updateCubitSize(width);
          });
        }

        Widget loadingPlaceholder() {
          if (showStaticPlaceholder) {
            return Container(width: width, color: backgroundColor);
          }
          return Container(
            width: width,
            color: backgroundColor,
            alignment: Alignment.center,
            child: SizedBox(
              width: 24,
              height: 24,
              child: M3ELoadingIndicator(size: 24, color: progressColor),
            ),
          );
        }

        final baseImage = _RevisionFileImage(
          File(widget.imagePath),
          UpscaledImageCache.revisionFor(widget.imagePath),
        );
        // 动图（GIF / APNG）绕过 ResizeImage，避免 targetWidth 破坏 Skia 多帧动画播放。
        final ImageProvider effectiveImage = _isAnimatedImage
            ? baseImage
            : ResizeImage.resizeIfNeeded(cacheWidth, null, baseImage);
        final BoxFit resolvedFit = widget.slice.isHalf && paintSize != null
            ? BoxFit.fill
            : BoxFit.contain;
        final Widget fallbackPage = _GaplessPageImage(
          image: effectiveImage,
          // 新页或文件修订必须重置首帧状态，不能沿用旧内容。
          key: ValueKey((widget.imagePath, _imageRevision)),
          width: width,
          height: paintSize?.height,
          // 真实尺寸尚未解析（或 paintSize 仍是 1:1.2 默认占位 / 刚切图）时，
          // BoxFit.fill 会把图片压扁或拉长；常规页统一用 BoxFit.contain 保持原比例，
          // 仅半页拆分沿用 BoxFit.fill（拆分只在真实尺寸到位后才触发）。
          fit: resolvedFit,
          alignment: widget.imageAlignment,
          placeholder: loadingPlaceholder,
          showEinkMask:
              canUseEinkMask && isActiveRowImage && !_einkDelayFinished,
          fadeIn: widget.fadeIn,
        );
        final Widget page = Align(
          alignment: widget.imageAlignment,
          child: !_isAnimatedImage
              ? fallbackPage
              : ListenableBuilder(
                  listenable: ReaderAnimatedFrameController.instance,
                  builder: (context, _) {
                    final session =
                        ReaderAnimatedFrameController.instance.activeSession;
                    if (session == null ||
                        !session.isReady ||
                        session.sourcePath != widget.imagePath) {
                      return fallbackPage;
                    }
                    return ListenableBuilder(
                      listenable: session,
                      builder: (context, _) {
                        final frameImage = session.currentFrameImage;
                        if (frameImage == null) return fallbackPage;
                        return RawImage(
                          key: const ValueKey('rossi_animated_frame_canvas'),
                          image: frameImage,
                          width: width,
                          height: paintSize?.height,
                          fit: resolvedFit,
                          alignment: widget.imageAlignment,
                        );
                      },
                    );
                  },
                ),
        );

        // 半页要在这里裁：这条路没有着色器，`Image` 自己没法只画半幅。
        // 盒子尺寸取 `LayoutBuilder` 的约束而不是 `context.screenWidth` —— 侧边
        // 留白开着时后者比 contentWidth 宽，拿它裁就是一条溢出红条（与上面
        // `width` 的取值同一回事）。
        final visiblePage = wrapPageSlice(
          page,
          slice: widget.slice,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );
        final trim = _trimRect;
        if (!readSetting.autoTrimPageMargins ||
            widget.slice.isHalf ||
            trim == null ||
            _rawWidth == null ||
            _rawHeight == null ||
            !constraints.hasBoundedWidth ||
            !constraints.hasBoundedHeight) {
          return visiblePage;
        }
        return PageTrimTransform(
          boxSize: Size(constraints.maxWidth, constraints.maxHeight),
          imageSize: Size(_rawWidth!, _rawHeight!),
          contentRect: trim,
          child: visiblePage,
        );
      },
    );
  }
}

/// 跟随图片内容的 key，而不是解码尺寸；状态与下方的 Image 一起重建。
class _GaplessPageImage extends StatefulWidget {
  const _GaplessPageImage({
    super.key,
    required this.image,
    required this.width,
    required this.height,
    required this.fit,
    required this.alignment,
    required this.placeholder,
    required this.showEinkMask,
    this.fadeIn = false,
  });

  final ImageProvider image;
  final double width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final Widget Function() placeholder;
  final bool showEinkMask;
  final bool fadeIn;

  @override
  State<_GaplessPageImage> createState() => _GaplessPageImageState();
}

class _GaplessPageImageState extends State<_GaplessPageImage> {
  bool _hasFrame = false;

  @override
  Widget build(BuildContext context) => Image(
    image: widget.image,
    width: widget.width,
    height: widget.height,
    fit: widget.fit,
    alignment: widget.alignment,
    gaplessPlayback: true,
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
      // 改宽时 Flutter 会重置新图片流的帧号，child 仍持有同一页的旧像素。
      // 占位只用于真正的首帧，不能在重采样期间把旧像素盖掉。
      _hasFrame = _hasFrame || frame != null || wasSynchronouslyLoaded;
      if (widget.showEinkMask) {
        return Container(width: widget.width, color: Colors.white);
      }
      if (widget.fadeIn && !wasSynchronouslyLoaded) {
        return AnimatedOpacity(
          opacity: _hasFrame ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: child,
        );
      }
      return _hasFrame ? child : widget.placeholder();
    },
  );
}

/// 把 [child] 按 [slice] 裁成半页：让子节点按**两倍宽**铺排，再用 [ClipRect]
/// 只露出左半或右半。
///
/// 机制与 `ImageSurface._wrapSlice` 逐行相同 —— 同一个语义才能保证 GPU 路与这条
/// 网络/文件路之间来回切（超分、翻页预览开关）时半页的位置不跳。
/// [PageSlice.full] 原样返回 [child]，因此未拆分的页面与拆分前完全一致。
///
/// 给 `OverflowBox` 的四条约束都是**定值**（min == max，紧约束），不是无界 ——
/// 这是这里唯一的雷：`OverflowBox` 一旦给子节点无界约束，`Row` 就会拿着无界
/// 约束参与命中测试并报 "Cannot hit test a render box with no size"（踩坑记录见
/// `read_mode_slot_builder.dart`）。所以不要把它改成只传 `maxWidth`。
///
/// 约束无界时（列模式在 `paintSize` 到位之前高度未定）根本没有可裁的盒子，
/// 只能原样交出去 —— 宁可看到整图，也不要 `SizedBox` 当场抛
/// "BoxConstraints forces an infinite height"。
Widget wrapPageSlice(
  Widget child, {
  required PageSlice slice,
  required double width,
  required double height,
}) {
  if (!slice.isHalf) return child;
  if (!width.isFinite || !height.isFinite) return child;
  return ClipRect(
    child: SizedBox(
      width: width,
      height: height,
      child: OverflowBox(
        minWidth: width * 2,
        maxWidth: width * 2,
        minHeight: height,
        maxHeight: height,
        alignment: slice == PageSlice.left
            ? Alignment.centerLeft
            : Alignment.centerRight,
        child: child,
      ),
    ),
  );
}
