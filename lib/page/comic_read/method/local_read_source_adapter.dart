import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/sr_session_guard.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/service/ocr/ocr_service.dart';
import 'package:zephyr/service/reader/reader_local_copy_preference.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/storage/path_util.dart';
import 'package:zephyr/video/model/animated_video_mode.dart';
import 'package:zephyr/video/model/video_media_kind.dart';
import 'package:zephyr/video/rossi_media_player_adapter.dart';
import 'package:zephyr/video/service/video_poster_service.dart' show sha1ish;
import 'package:zephyr/video/service/video_waveform_service.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/i18n/strings.g.dart';

export 'package:zephyr/util/storage/path_util.dart'
    show isLocalComicSource, isLocalPictureRequest, normalizeLocalComicPath;

/// 管理当前活跃的本地 GPU 呈现阅读会话。
class LocalReadSession {
  LocalReadSession._();

  static final LocalReadSession instance = LocalReadSession._();

  PageSource? _currentSource;
  GpuPresentController? _presenter;

  PageSource? get currentSource => _currentSource;
  GpuPresentController? get presenter => _presenter;

  /// 初始化或获取当前 GPU 呈现控制器
  GpuPresentController getOrCreatePresenter() {
    if (_presenter == null) {
      final presenter = GpuPresentController();
      presenter.start();
      _presenter = presenter;
    }
    return _presenter!;
  }

  /// 设置当前打开的来源
  void setSource(PageSource source) {
    if (!identical(_currentSource, source)) {
      unawaited(_currentSource?.close());
      _currentSource = source;
      // 换书 / 换章：译文页的归属与临时输入必须跟着清，
      // 否则旧书某页的「已翻译」会贴到新书同一序号的页上。
      TranslatedPageController.instance.reset();
      // 超分的书级开关要知道「现在读的是哪本书」。必须在这里写：呈现器在构造里
      // 就读初值，那时它自己还没推过任何一页，只有读会话知道身份。
      RealSrBookScope.setActiveLocalBook(source.path);
    }
  }

  /// 释放资源
  Future<void> dispose({String? expectedPath}) async {
    if (expectedPath != null && _currentSource?.path != expectedPath) return;
    final source = _currentSource;
    final presenter = _presenter;
    _currentSource = null;
    _presenter = null;
    // ADR-0018 Consequences 那条「退出阅读 / 切章时必须取消在途推理」：
    // 在途的成品页构建要认自己过期（一页十几秒，退出后还在烧 CPU），
    // 归属与临时输入也要一起清 —— 呈现器马上就要没了，那些路径没有归宿。
    TranslatedPageController.instance.reset();
    // 译文那三个模型会话（检测+识别+擦字 约 670 MB 常驻）是**跨页复用**的，
    // 复用的边界就是「还在读」：人离开阅读器了，就没有下一页要省这 2 s，必须交还。
    // 换章（上面 `setSource` 那条 `reset()`）**不**跟着交 —— 人还在读，下一张多半还要译，
    // 那一页省下的 ~2 s 才是应得的。
    OcrService.instance.releaseSessions();
    // 超分两条原生引擎的模型同理：mImage ONNX 的 CoreML/DirectML 会话与
    // CoreML 插件的 MLModel 在读书期间跨页复用，人走了就交还
    // （Rust 侧另有 10 分钟空闲清扫兜底，这里是「退出即还」的快路径）。
    // 视频物化账本一并清：4 GiB 磁盘额度不该陪着一个已经关掉的书。
    unawaited(SrSessionGuard.release());
    unawaited(rossiVideoMaterializer.clearAll());
    // 先摘走旧引用，再异步释放；换书期间不能把新来源/新纹理一并清掉。
    presenter?.dispose();
    // 呈现器**没了之后**再撤「当前这本书」：反过来的话，还活着的呈现器会收到一条
    // 「书变成 null」的通知，于是按全局值在这个正被释放的会话上再起一次超分。
    RealSrForceUpscale.instance.reset();
    RealSrBookScope.setActiveLocalBook(null);
    final closingSource = source?.close();
    // 视频侧的两份缓存跟着会话一起收：海报服务里挂着一个 mpv 实例
    // （它只有 60 s 空闲定时器兜底），波形列的键是**物化后的临时路径**，
    // 退出阅读后那些路径必然失效，留着条目只是占着 24 格名额。
    final closingPosters = rossiVideoPosterService.shutdown();
    VideoWaveformService.instance.clearCache();
    await closingSource;
    await closingPosters;
  }
}

int _openingGeneration = 0;

/// 将本地漫画归档/文件夹解析为 Breeze 阅读器所需的 [NormalComicEpInfo]
Future<NormalComicEpInfo> getLocalComicEpInfo(
  String path, {
  bool Function()? isCancelled,
}) async {
  final generation = ++_openingGeneration;
  bool cancelled() =>
      generation != _openingGeneration || (isCancelled?.call() ?? false);
  await ReaderLocalCopyPreference.ensureLoaded();
  final videoSettings = await VideoSettingsStore.instance.load();
  if (cancelled()) throw StateError('Reader closed');
  final result = await LocalPageSource.openForReading(
    path,
    copyToInternal: ReaderLocalCopyPreference.enabled.value,
    cancelled: cancelled,
  );

  switch (result) {
    case PageSourceRejected(:final message):
      throw StateError(t.reader.cannotOpenLocalComic(error: message));

    case PageSourceOpened(:final source):
      if (cancelled()) {
        await source.close();
        throw StateError('Reader closed');
      }
      LocalReadSession.instance.setSource(source);
      LocalReadSession.instance.getOrCreatePresenter();

      final String name = p.basename(path);
      final docs = <Doc>[];
      // 「动图当视频播」是用户开关（默认关），关掉时下面这条判定恒为 false，
      // 行为与改造前逐字一致 —— 所以在这里读一次设置是安全的。
      // 视频页要找「同归档里的同名字幕」，所以整本条目名要先备好。
      final List<String> allEntryNames = <String>[
        for (final page in source.pages) page.name,
      ];

      for (int i = 0; i < source.pageCount; i++) {
        final pageRef = source.pages[i];
        final bool isVideo =
            mediaKindOf(pageRef.name) == RossiMediaKind.video ||
            shouldOpenAnimatedImageAsVideo(
              pageRef.name,
              enabled: videoSettings.animatedVideoEnabled,
              keywords: videoSettings.animatedVideoKeywords,
            );
        docs.add(
          Doc(
            originalName: pageRef.name,
            path: i.toString(),
            fileServer: path,
            id: i.toString(),
            storageChapterId: path,
            extern: <String, dynamic>{
              'localIndex': i,
              'localPath': path,
              'isLocalGpu': true,
              // 「这一页是视频」必须在建页表时定下来：GPU 上屏那条路是按
              // 「一页 = 一张位图」设计的，走到那一步才发现是视频就晚了。
              'isVideo': isVideo,
              'videoEntryName': pageRef.name,
              if (isVideo) 'videoSiblings': allEntryNames,
            },
          ),
        );
      }

      return NormalComicEpInfo(
        length: docs.length,
        epPages: docs.length.toString(),
        docs: docs,
        epId: path,
        epName: name,
      );
  }
}

// `normalizeLocalComicPath` 已搬到 `util/path_util.dart`（超分的书级覆盖键也要用它，
// 不能让设置层反过来依赖读会话这个文件）。它跟着 `path_util.dart` 一起 re-export，
// 原有调用点不用动。

/// 在目录书的页表里找「点开的那一张」排在第几页。
///
/// 文件夹来源的页名是相对路径（递归那一档带目录前缀，平铺那一档就是文件名本身），
/// 所以既要按整名比，也要按尾部比。对不上（文件被移走、改名）返回 null。
int? findLocalEntryHintIndex(List<Doc> docs, String hint) {
  if (hint.isEmpty) return null;
  for (var i = 0; i < docs.length; i++) {
    final name = docs[i].originalName;
    if (name == hint || name.endsWith('/$hint')) return i;
  }
  return null;
}

/// 封面用的页下标：**页序现在含视频条目**，直接取第 0 页可能把一个 mp4 的字节
/// 当 jpg 写进封面缓存（症状是封面永久白图，且因为按路径哈希缓存了，改不回来）。
int firstImagePageIndex(PageSource source) {
  final pages = source.pages;
  for (var i = 0; i < pages.length; i++) {
    if (!isVideoName(pages[i].name)) return i;
  }
  return 0;
}

/// 确保本地漫画有可展示的封面图片，并返回其本地绝对文件路径。
///
/// 若为目录且首项为图片文件，直接返回其磁盘绝对路径。
/// 若为归档包（ZIP/RAR/CBZ/CBR 等），提取首页字节并缓存至本地缓存目录中。
Future<String?> ensureLocalComicCover(String comicPath) async {
  try {
    final normalized = normalizeLocalComicPath(comicPath);
    final file = File(normalized);
    final isDir = Directory(normalized).existsSync();
    final isFile = file.existsSync();

    if (!isDir && !isFile) {
      return null;
    }

    final cachePath = await getCachePath();
    final coversDir = Directory(p.join(cachePath, 'local_covers'));
    if (!coversDir.existsSync()) {
      await coversDir.create(recursive: true);
    }
    final keyHash = md5.convert(utf8.encode(normalized)).toString();
    final cachedCoverFile = File(p.join(coversDir.path, '$keyHash.jpg'));
    if (cachedCoverFile.existsSync()) {
      return cachedCoverFile.path;
    }

    // 检查当前阅读会话是否正好持有此漫画
    final currentSource = LocalReadSession.instance.currentSource;
    if (currentSource != null &&
        normalizeLocalComicPath(currentSource.path) == normalized) {
      final cover = await _coverFromSource(currentSource, cachedCoverFile);
      if (cover != null) return cover;
    }

    // 独立打开并提取首页
    final openRes = await LocalPageSource.open(normalized);
    if (openRes is PageSourceOpened) {
      try {
        final cover = await _coverFromSource(openRes.source, cachedCoverFile);
        if (cover != null) return cover;
      } finally {
        await openRes.source.close();
      }
    }
  } catch (e, st) {
    logger.w('获取或生成本地漫画封面失败: $comicPath', error: e, stackTrace: st);
  }
  return null;
}

/// 从来源取一张**能当封面的图**，必要时落盘到 [cachedCoverFile]；拿不到返回 null。
///
/// 三条路，顺序即优先级：
/// 1. 第一个非视频页就在磁盘上（文件夹来源）→ 路径直接用，零成本；
/// 2. 有非视频页但只在归档里 → 取字节写进封面缓存；
/// 3. 整本都只有视频条目 → 取海报帧。
///
/// 第 3 条不能省成「拿第 0 页的字节当 jpg」：那是把一个 mp4 的头几十字节写进
/// **按路径哈希**的封面缓存，症状是封面永久白图、重开也不恢复。
Future<String?> _coverFromSource(
  PageSource source,
  File cachedCoverFile,
) async {
  final index = firstImagePageIndex(source);
  final hasImagePage = source.pages.any((page) => !isVideoName(page.name));
  if (hasImagePage) {
    final directPath = await source.getPageFilePath(index);
    if (directPath != null) {
      // 持久化封面不能指向随阅读会话删除的临时路径。
      final original = source.rasterTargetFor(index)?.path == source.path
          ? directPath
          : (await FileSystemEntity.isDirectory(source.path)
                ? p.join(source.path, source.pages[index].name)
                : source.path);
      if (await File(original).exists()) return original;
    }
    final bytes = await source.getPageBytes(index);
    if (bytes == null || bytes.isEmpty) return null;
    await cachedCoverFile.writeAsBytes(bytes, flush: true);
    return cachedCoverFile.path;
  }

  final direct = await source.getPageFilePath(index);
  final Uint8List? poster;
  if (direct != null && File(direct).existsSync()) {
    poster = await rossiVideoPosterService.posterForFile(direct);
  } else {
    final bytes = await source.getPageBytes(index);
    if (bytes == null || bytes.isEmpty) return null;
    final name = index < source.pages.length ? source.pages[index].name : '';
    poster = await rossiVideoPosterService.posterForBytes(
      identityKey: sha1ish('${source.path}|$name|${bytes.lengthInBytes}'),
      readBytes: () async => bytes,
    );
  }
  if (poster == null || poster.isEmpty) return null;
  await cachedCoverFile.writeAsBytes(poster, flush: true);
  return cachedCoverFile.path;
}
