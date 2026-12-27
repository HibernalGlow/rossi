import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path/path.dart' as p;
import 'package:zephyr/reader/local_read_copy.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/src/rust/api/local.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 本地来源（图片/视频文件、文件夹、CBZ / CBR）在 [PageSource] 上的实现。
///
/// # 它同时是**会话的唯一持有者**
///
/// `wulfperl` 的会话 id 在这里归口：打开、取页、关闭都经过这一个对象。
/// 这不是整洁问题 —— 会话是判据 D 的观测对象（`localOpenSessionCount()`
/// 不允许单调上升），而**会话泄漏不体现在 RSS 里**，只能靠计数看。
/// 收敛之前，界面自己存着 id 且 `dispose` 里从不关闭，于是「重复打开同一本书」
/// 与「切页时换源」都会各漏一个会话。
///
/// # 与 GPU 路的关系
///
/// GPU 路**不走这里取像素**：它拿 [rasterTargetFor] 给出的 `(path, index)`，
/// 由 native 侧自己打开文件、自己解码（像素不过桥）。两侧能对同一页达成一致，
/// 是因为跑的是同一份枚举代码（`rossi_gpu_present` 依赖 `wulfperl`），
/// 而不是因为在这里做了什么同步 —— 所以页数要被交叉校验，见 [GpuPresentController]。
class LocalPageSource implements PageSource, TranslationScopeBearing {
  /// 位置参数而不是命名参数：字段是私有的，而**命名参数不能以下划线开头**，
  /// 于是「命名 + 私有字段」只能退化成初始化列表赋值（会被 lint 判为多余）。
  /// 这个构造函数本来也只有内部调用点，不值得为它换一套字段命名。
  LocalPageSource._(this._id, this._path, this._kind, this._pages, this._copy);

  final BigInt _id;
  final String _path;
  final LocalReadCopy? _copy;
  String get _readPath => _copy?.path ?? _path;
  final LocalSourceKind _kind;
  final List<PageRef> _pages;

  bool _closed = false;

  /// Rust 侧 `wulfperl` 会话 id（供 Rust 侧直读管线复用，免跨桥拷贝像素）。
  BigInt get sessionId => _id;

  @override
  String get path => _path;

  /// 本地档的成品页也按「哪一章」分档了。
  ///
  /// 这个洞比在线那一路更早存在：缓存目录只由「配置指纹 + 页号」决定，
  /// 于是看完 A 本第 5 页再打开 B 本第 5 页，命中的是 A 本那张 —— 端出来的画面
  /// 是另一本书，而芯片会说它是译文页。之前没暴露出来，只因为一次只开一个来源，
  /// 要撞车得跨会话翻回旧产物。
  @override
  String? get translationCacheScope =>
      localTranslationCacheScope(_path, _pages.length);

  @override
  List<PageRef> get pages => _pages;

  @override
  int get pageCount => _pages.length;

  /// 打开一个本地来源。
  ///
  /// 返回联合而不是抛异常，理由与 FFI 层一致：**拒绝是预期结果之一**，
  /// 而调用方要对不同类别给不同的下一步动作。抛异常会把「这本是固实 RAR」
  /// 和「程序出错了」压成同一条提示。
  static Future<PageSourceOpen> open(String path) => _open(path);

  /// 只改变文件读取位置。书架、历史、翻译和超分始终使用原书身份。
  static Future<PageSourceOpen> openForReading(
    String path, {
    required bool copyToInternal,
    required bool Function() cancelled,
    Directory? cacheRoot,
  }) async {
    if (!copyToInternal) return open(path);
    List<PageRef>? folderPages;
    if (await FileSystemEntity.isDirectory(path)) {
      final indexed = await open(path);
      if (indexed is! PageSourceOpened) return indexed;
      folderPages = indexed.source.pages;
      await indexed.source.close();
    }
    if (cancelled()) throw StateError('Reader closed');

    LocalReadCopy? copy;
    try {
      copy = await LocalReadCopy.create(
        path,
        folderPages: folderPages,
        cancelled: cancelled,
        cacheRoot: cacheRoot,
      );
      if (cancelled()) throw StateError('Reader closed');
      final result = await _open(path, copy);
      if (result is PageSourceOpened) {
        copy = null; // 清理责任移交给已打开的来源。
        final pages = result.source.pages;
        if (!cancelled() &&
            (folderPages == null || _samePages(pages, folderPages))) {
          return result;
        }
        await result.source.close();
      }
    } on Exception catch (error) {
      if (!cancelled()) debugPrint('Local reader copy unavailable: $error');
    } finally {
      await copy?.release();
    }
    if (cancelled()) throw StateError('Reader closed');
    // 复制途中目录可能发生了变化，回退时重新枚举。
    return open(path);
  }

  static bool _samePages(List<PageRef> pages, List<PageRef> original) {
    if (pages.length != original.length) return false;
    for (var i = 0; i < pages.length; i++) {
      if (pages[i].name != original[i].name ||
          pages[i].size != original[i].size) {
        return false;
      }
    }
    return true;
  }

  static Future<PageSourceOpen> _open(
    String path, [
    LocalReadCopy? copy,
  ]) async {
    final LocalSourceOpenResult result = await openLocalSource(
      path: copy?.path ?? path,
    );

    final LocalSourceInfo? info = result.source;
    if (info == null) {
      final LocalRejection? rejection = result.rejection;
      return PageSourceRejected(
        kind: _rejectionKind(rejection?.kind),
        message: rejection?.message ?? t.reader.cannotOpenPath(path: path),
      );
    }

    final List<LocalPageInfo> pages;
    try {
      pages = await localSourcePages(id: info.id);
    } catch (_) {
      localClose(id: info.id);
      rethrow;
    }
    if (pages.isEmpty) {
      // 空来源在本地核心是**正常打开**，但一个 0 页的来源没有任何可用性。
      // 在这里就关掉会话并按 `empty` 归类，免得界面显示「0 / 0 页」
      // 却说不清是"还没打开"还是"打开了但没有页" —— 这两种要给的提示完全不同。
      localClose(id: info.id);
      return PageSourceRejected(
        kind: PageSourceRejectionKind.empty,
        message: switch (info.kind) {
          LocalSourceKind.folder => '这个文件夹里没有可显示的图片或视频',
          LocalSourceKind.zip => '这个压缩包里没有可显示的图片或视频',
          LocalSourceKind.rar => '这个压缩包里没有可显示的图片或视频',
          LocalSourceKind.mediaFile => '这个文件没有可显示的页面',
        },
      );
    }

    final List<PageRef> refs = <PageRef>[
      for (final LocalPageInfo page in pages)
        PageRef(index: page.index, name: page.name, size: page.size),
    ];
    return PageSourceOpened(
      LocalPageSource._(
        info.id,
        copy == null ? info.path : path,
        info.kind,
        refs,
        copy,
      ),
    );
  }

  @override
  RasterTargetRef? rasterTargetFor(int index) {
    if (index < 0 || index >= _pages.length) {
      return null;
    }
    return RasterTargetRef(path: _readPath, index: index);
  }

  @override
  Future<PageLoadOutcome> load(
    int index, {
    int? targetWidth,
    PageLoadIntent intent = PageLoadIntent.interactive,
  }) async {
    final LocalPageDecodeResult result = await localPagePixels(
      id: _id,
      index: index,
      targetWidth: targetWidth,
      priority: switch (intent) {
        PageLoadIntent.interactive ||
        PageLoadIntent.seek => LocalPageLoadPriority.high,
        PageLoadIntent.prefetch => LocalPageLoadPriority.normal,
      },
      // 跳页 / 快翻（`seek`）走 `LatestSeek` 立刻作废同一会话里还在排队的旧请求；
      // 普通顺序翻页与预取继续走 `Sequential`。
      contract: switch (intent) {
        PageLoadIntent.seek => LocalPageLoadContract.latestSeek,
        PageLoadIntent.interactive ||
        PageLoadIntent.prefetch => LocalPageLoadContract.sequential,
      },
    );

    final LocalPagePixels? pixels = result.pixels;
    if (pixels != null) {
      return PageLoaded(
        RasterPageContent(
          width: pixels.width,
          height: pixels.height,
          sourceWidth: pixels.sourceWidth,
          sourceHeight: pixels.sourceHeight,
          rgba: pixels.rgba,
        ),
      );
    }

    final LocalDecodeFailure? failure = result.failure;
    return PageLoadFailed(
      kind: _failureKind(failure?.kind),
      message: failure?.message ?? t.reader.pageDecodeFailed(n: index + 1),
    );
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    try {
      localClose(id: _id);
    } finally {
      await _copy?.release();
    }
  }

  @override
  Future<String?> getPageFilePath(int index) async {
    if (_closed || index < 0 || index >= _pages.length) return null;
    final file = switch (_kind) {
      LocalSourceKind.mediaFile => File(_readPath),
      LocalSourceKind.folder => File(p.join(_readPath, _pages[index].name)),
      LocalSourceKind.zip || LocalSourceKind.rar => null,
    };
    if (file == null) return null;
    if (file.existsSync()) {
      return file.path;
    }
    return null;
  }

  @override
  Future<Uint8List?> getPageBytes(int index) async {
    if (_closed || index < 0 || index >= _pages.length) return null;
    try {
      // FRB 2.12 对 Vec<u8> 已直接返回 Uint8List，不再用 Uint8List.fromList 做二次拷贝。
      return await localPageBytes(id: _id, index: index);
    } catch (_) {
      return null;
    }
  }

  /// FFI 枚举 → 本层枚举。**逐项写出而不是 `default`**：
  /// 上游加一个拒绝类别时这里会编译不过，而不是静默归到 `io`。
  static PageSourceRejectionKind _rejectionKind(LocalRejectionKind? kind) {
    switch (kind) {
      case LocalRejectionKind.unknownFormat:
        return PageSourceRejectionKind.unknownFormat;
      case LocalRejectionKind.rarSolid:
        return PageSourceRejectionKind.rarSolid;
      case LocalRejectionKind.rarNestedArchive:
        return PageSourceRejectionKind.rarNestedArchive;
      case LocalRejectionKind.rarEncrypted:
        return PageSourceRejectionKind.rarEncrypted;
      case LocalRejectionKind.notFound:
        return PageSourceRejectionKind.notFound;
      case LocalRejectionKind.io:
        return PageSourceRejectionKind.io;
      case null:
        return PageSourceRejectionKind.io;
    }
  }

  static PageLoadFailureKind _failureKind(LocalDecodeFailureKind? kind) {
    switch (kind) {
      case LocalDecodeFailureKind.shellOnlyFormat:
        return PageLoadFailureKind.shellOnlyFormat;
      case LocalDecodeFailureKind.decodeFailed:
        return PageLoadFailureKind.decodeFailed;
      case LocalDecodeFailureKind.cancelled:
        return PageLoadFailureKind.cancelled;
      case null:
        return PageLoadFailureKind.decodeFailed;
    }
  }
}

/// 本地一章的**成品页源身份**：`local|<规范化路径>|<页数>`。
///
/// # 为什么带页数
///
/// 换进同一批归档/文件夹（补页、删页）之后，页号与内容的对应关系就变了；
/// 只按路径分档的话，第 5 页会继续命中「补页之前的第 5 页」。页数是能免费拿到的
/// 最小信号。
/// **换内容而页数不变**（同名替换一本）这把尺量不出来 —— 要量得引入内容哈希，
/// 那是超分缓存同样没做的事（它的键是 `路径.hashCode + 页号`，见
/// `GpuPresentController._cacheFileName`），这里不单独开一条。
///
/// # 为什么不写进在线那档的格式
///
/// 在线档是 `图源|漫画|章节` 三段可读 id，本地只有文件系统路径可用；
/// 前缀 `local|` 就是为了让 `manifest.json` 里一眼能看出这一档走的是哪条路。
String localTranslationCacheScope(String path, int pageCount) =>
    'local|${p.canonicalize(path)}|$pageCount';
