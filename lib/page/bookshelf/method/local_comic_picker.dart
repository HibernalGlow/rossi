import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/util/storage/get_path.dart';

const MethodChannel _filePickerChannel = MethodChannel(
  'com.zephyr.breeze/file_picker',
);

const List<String> localComicArchiveExtensions = <String>[
  'cbz',
  'cbr',
  'cb7',
  'cbt',
  'zip',
  'rar',
  '7z',
  'tar',
];

const List<String> localComicImageExtensions = <String>[
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'bmp',
];

enum LocalComicPickKind { archive, directory, multiImage }

/// 统一导入选择请求，供 Skwir/NSH 面板与原系统选择器共用同一筛选与约束口径。
final class LocalComicPickRequest {
  LocalComicPickRequest({
    required this.kind,
    Iterable<String> allowedExtensions = const <String>[],
    this.maxCount,
    this.targetChapterId,
  }) : allowedExtensions = List<String>.unmodifiable(
         allowedExtensions
             .map((e) => e.trim().replaceFirst(RegExp(r'^\.+'), '').toLowerCase())
             .where((e) => e.isNotEmpty)
             .toSet(),
       );

  final LocalComicPickKind kind;
  final List<String> allowedExtensions;
  final int? maxCount;
  final String? targetChapterId;

  bool acceptsPath(String filePath) {
    if (kind == LocalComicPickKind.directory) return true;
    if (allowedExtensions.isEmpty) return true;
    final ext = p.extension(filePath).replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
    return ext.isNotEmpty && allowedExtensions.contains(ext);
  }
}

/// 用户选中的外部漫画来源（归档或目录）。
class LocalComicPickResult {
  const LocalComicPickResult({
    required this.path,
    required this.isDirectory,
    this.cleanupRoot,
    this.treeUri,
    this.permissionOk,
  });

  final String path;
  final bool isDirectory;

  /// Android 原生选择器或兼容提供器复制到临时目录的路径；导入结束后由最后使用者清理。
  final String? cleanupRoot;

  /// Android SAF 原始目录 URI。导入路径仍指向独立的临时副本。
  final String? treeUri;

  /// Android 已确认 [treeUri] 的持久读取授权时为 true。
  final bool? permissionOk;
}

/// 编辑页指定章节多图导入选择结果，严格保持用户选中顺序。
class LocalComicImagePickResult {
  const LocalComicImagePickResult({
    required this.paths,
    this.targetChapterId,
    this.cleanupRoot,
  });

  final List<String> paths;
  final String? targetChapterId;
  final String? cleanupRoot;
}

/// 浏览、确认选择、提交导入分别计数（design.md 6.2）。
final class LocalComicImportMetrics {
  int browseCount = 0;
  int confirmSelectionCount = 0;
  int commitImportCount = 0;

  void recordBrowse() => browseCount++;
  void recordConfirmSelection() => confirmSelectionCount++;
  void recordCommitImport() => commitImportCount++;

  void reset() {
    browseCount = 0;
    confirmSelectionCount = 0;
    commitImportCount = 0;
  }
}

final LocalComicImportMetrics localComicImportMetrics = LocalComicImportMetrics();

/// 可插拔的导入选择器委托（宿主可注入 Skwir/NSH 选择器，独立 Rossi 默认走原系统实现）。
abstract interface class LocalComicPickerDelegate {
  Future<LocalComicPickResult?> pickArchive(LocalComicPickRequest request);
  Future<LocalComicPickResult?> pickDirectory(LocalComicPickRequest request);
  Future<LocalComicImagePickResult?> pickImages(LocalComicPickRequest request);
}

final class LocalComicPickerRegistry {
  LocalComicPickerRegistry._();
  static final LocalComicPickerRegistry instance = LocalComicPickerRegistry._();

  LocalComicPickerDelegate? delegate;
  bool _inFlight = false;

  bool get isBusy => _inFlight;

  Future<T?> runSingleFlight<T>(Future<T?> Function() action) async {
    if (_inFlight) return null;
    _inFlight = true;
    try {
      return await action();
    } finally {
      _inFlight = false;
    }
  }
}

/// 将调用方允许的扩展名列表与系统支持的归档扩展名求交集。
List<String> resolveArchiveExtensions(Iterable<String>? callerExtensions) {
  if (callerExtensions == null) return localComicArchiveExtensions;
  final normalized = callerExtensions
      .map((e) => e.trim().replaceFirst(RegExp(r'^\.+'), '').toLowerCase())
      .where((e) => e.isNotEmpty)
      .toSet();
  return localComicArchiveExtensions
      .where(normalized.contains)
      .toList(growable: false);
}

Future<LocalComicPickResult?> pickLocalComicArchive({
  Iterable<String>? allowedExtensions,
}) {
  return LocalComicPickerRegistry.instance.runSingleFlight(() async {
    final extensions = resolveArchiveExtensions(allowedExtensions);
    if (extensions.isEmpty) return null;
    final request = LocalComicPickRequest(
      kind: LocalComicPickKind.archive,
      allowedExtensions: extensions,
    );
    localComicImportMetrics.recordBrowse();

    final custom = LocalComicPickerRegistry.instance.delegate;
    if (custom != null) {
      final result = await custom.pickArchive(request);
      if (result == null) return null;
      if (result.path.trim().isEmpty || !request.acceptsPath(result.path)) {
        await cleanupLocalComicPickCache(result.cleanupRoot);
        return null;
      }
      localComicImportMetrics.recordConfirmSelection();
      return result;
    }

    // 浏览器只能拿到 blob: 路径，无法交给本地文件导入流程。
    if (isWeb) return null;
    if (BreezePlatform.isAndroid) {
      final destDir = await _createAndroidPickCacheDir();
      try {
        final payload = await _filePickerChannel.invokeMapMethod<String, dynamic>(
          'pickComicArchive',
          {'destDir': destDir},
        );
        if (payload == null) {
          await cleanupLocalComicPickCache(destDir);
          return null;
        }
        final path = payload['path']?.toString() ?? '';
        final cleanup = payload['cleanupRoot']?.toString() ?? destDir;
        if (path.isEmpty || !request.acceptsPath(path)) {
          await cleanupLocalComicPickCache(cleanup);
          return null;
        }
        localComicImportMetrics.recordConfirmSelection();
        return LocalComicPickResult(
          path: path,
          isDirectory: false,
          cleanupRoot: cleanup,
        );
      } on PlatformException catch (e) {
        await cleanupLocalComicPickCache(destDir);
        throw StateError(e.message ?? e.code);
      }
    }

    final typeGroup = XTypeGroup(
      label: 'comic archives',
      extensions: extensions,
      uniformTypeIdentifiers: const <String>[
        'public.zip-archive',
        'com.rarlab.rar-archive',
        'org.7-zip.7-zip-archive',
        'public.tar-archive',
        'public.data',
      ],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null || !request.acceptsPath(file.path)) return null;
    localComicImportMetrics.recordConfirmSelection();
    return LocalComicPickResult(path: file.path, isDirectory: false);
  });
}

Future<LocalComicPickResult?> pickLocalComicDirectory() {
  return LocalComicPickerRegistry.instance.runSingleFlight(() async {
    final request = LocalComicPickRequest(kind: LocalComicPickKind.directory);
    localComicImportMetrics.recordBrowse();

    final custom = LocalComicPickerRegistry.instance.delegate;
    if (custom != null) {
      final result = await custom.pickDirectory(request);
      if (result == null) return null;
      if (result.path.trim().isEmpty || !result.isDirectory) {
        await cleanupLocalComicPickCache(result.cleanupRoot);
        return null;
      }
      localComicImportMetrics.recordConfirmSelection();
      return result;
    }

    // 浏览器没有真正的目录句柄，目录导入在 Web 上不可用。
    if (isWeb) return null;
    if (BreezePlatform.isIOS) return null;
    // OHOS(非 PC/2in1)不支持目录选择，文件夹导入入口在上层隐藏；这里防御性返回。
    if (isOhos) return null;

    if (BreezePlatform.isAndroid) {
      final destDir = await _createAndroidPickCacheDir();
      try {
        final payload = await _filePickerChannel.invokeMapMethod<String, dynamic>(
          'pickComicDirectory',
          {'destDir': destDir},
        );
        if (payload == null) {
          await cleanupLocalComicPickCache(destDir);
          return null;
        }
        final path = payload['path']?.toString() ?? '';
        final cleanup = payload['cleanupRoot']?.toString() ?? destDir;
        if (path.isEmpty) {
          await cleanupLocalComicPickCache(cleanup);
          return null;
        }
        localComicImportMetrics.recordConfirmSelection();
        return LocalComicPickResult(
          path: path,
          isDirectory: true,
          cleanupRoot: cleanup,
          treeUri: payload['treeUri']?.toString(),
          permissionOk: payload['permissionOk'] == true,
        );
      } on PlatformException catch (e) {
        await cleanupLocalComicPickCache(destDir);
        throw StateError(e.message ?? e.code);
      }
    }

    final path = await getDirectoryPath();
    if (path == null || path.trim().isEmpty) return null;
    localComicImportMetrics.recordConfirmSelection();
    return LocalComicPickResult(path: path, isDirectory: true);
  });
}

/// 编辑页指定章节多图选择：严格保持选中顺序、扩展名白名单与可选数量上限。
Future<LocalComicImagePickResult?> pickLocalComicImages({
  String? targetChapterId,
  Iterable<String> allowedExtensions = localComicImageExtensions,
  int? maxCount,
}) {
  return LocalComicPickerRegistry.instance.runSingleFlight(() async {
    final request = LocalComicPickRequest(
      kind: LocalComicPickKind.multiImage,
      allowedExtensions: allowedExtensions,
      maxCount: maxCount,
      targetChapterId: targetChapterId,
    );
    localComicImportMetrics.recordBrowse();

    List<String> sanitizeOrdered(Iterable<String> rawPaths) {
      final seen = <String>{};
      final ordered = <String>[];
      for (final raw in rawPaths) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty || !seen.add(trimmed)) continue;
        if (!request.acceptsPath(trimmed)) continue;
        ordered.add(trimmed);
        if (maxCount != null && maxCount > 0 && ordered.length >= maxCount) {
          break;
        }
      }
      return ordered;
    }

    final custom = LocalComicPickerRegistry.instance.delegate;
    if (custom != null) {
      final result = await custom.pickImages(request);
      if (result == null) return null;
      final ordered = sanitizeOrdered(result.paths);
      if (ordered.isEmpty) {
        await cleanupLocalComicPickCache(result.cleanupRoot);
        return null;
      }
      localComicImportMetrics.recordConfirmSelection();
      return LocalComicImagePickResult(
        paths: List<String>.unmodifiable(ordered),
        targetChapterId: result.targetChapterId ?? targetChapterId,
        cleanupRoot: result.cleanupRoot,
      );
    }

    final typeGroup = XTypeGroup(
      label: 'images',
      extensions: request.allowedExtensions,
    );
    final files = await openFiles(acceptedTypeGroups: [typeGroup]);
    final ordered = sanitizeOrdered(files.map((file) => file.path));
    if (ordered.isEmpty) return null;
    localComicImportMetrics.recordConfirmSelection();
    return LocalComicImagePickResult(
      paths: List<String>.unmodifiable(ordered),
      targetChapterId: targetChapterId,
    );
  });
}

Future<void> cleanupLocalComicPickCache(String? path) async {
  if (path == null || path.trim().isEmpty) return;
  try {
    final dir = Directory(path);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  } catch (_) {}
}

Future<String> _createAndroidPickCacheDir() async {
  final cachePath = await getCachePath();
  final dir = Directory(
    p.join(
      cachePath,
      'local_comic_import',
      'pick_${DateTime.now().microsecondsSinceEpoch}',
    ),
  );
  await dir.create(recursive: true);
  return dir.path;
}
