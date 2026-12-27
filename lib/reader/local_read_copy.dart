import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:zephyr/reader/page_source.dart';

/// 单次打开独占一个临时目录。退出即删，不靠原盘时间戳命中旧副本。
class LocalReadCopy {
  LocalReadCopy._(this._directory, this.path);

  final Directory _directory;
  final String path;
  static const _prefix = 'session-';
  static final _active = <String>{};

  /// 文件夹只搬 Rust 已枚举的页，保留相对目录，跳过同目录其他资料。
  static Future<LocalReadCopy> create(
    String original, {
    required List<PageRef>? folderPages,
    required bool Function() cancelled,
    Directory? cacheRoot,
  }) async {
    // 便携模式的 getCachePath 可能也在外接盘上，直接使用系统应用缓存。
    final cache = cacheRoot ?? await getApplicationCacheDirectory();
    final root = await Directory(p.join(cache.path, 'rossi_reader_copies'))
        .create(recursive: true);
    await _clearAbandoned(root);
    final directory = await root.createTemp(_prefix);
    _active.add(directory.path);
    final copy = LocalReadCopy._(
      directory,
      p.join(
        directory.path,
        folderPages == null ? p.basename(original) : 'pages',
      ),
    );
    try {
      final buffer = Uint8List(1024 * 1024);
      if (folderPages == null) {
        await _copyFile(original, copy.path, buffer, cancelled);
      } else {
        for (final page in folderPages) {
          final name = page.name;
          if (p.isAbsolute(name) || p.split(name).contains('..')) {
            throw const FileSystemException('Invalid local page name');
          }
          await _copyFile(
            p.join(original, name),
            p.join(copy.path, name),
            buffer,
            cancelled,
          );
        }
      }
      return copy;
    } catch (_) {
      await copy.release();
      rethrow;
    }
  }

  static Future<void> _copyFile(
    String from,
    String to,
    Uint8List buffer,
    bool Function() cancelled,
  ) async {
    if (cancelled()) throw const FileSystemException('Reader closed');
    final source = File(from);
    final before = await source.stat();
    if (before.type != FileSystemEntityType.file) {
      throw FileSystemException('Missing local page', from);
    }
    final target = File(to);
    await target.parent.create(recursive: true);
    final input = await source.open();
    try {
      final output = await target.open(mode: FileMode.writeOnly);
      try {
        var written = 0;
        while (written < before.size) {
          if (cancelled()) throw const FileSystemException('Reader closed');
          final count = await input.readInto(buffer);
          if (count == 0) break;
          await output.writeFrom(buffer, 0, count);
          written += count;
        }
      } finally {
        await output.close();
      }
    } finally {
      await input.close();
    }
    final after = await source.stat();
    if (after.size != before.size ||
        after.modified != before.modified ||
        await target.length() != before.size) {
      throw FileSystemException('Local book changed while copying', from);
    }
  }

  Future<void> release() async {
    _active.remove(_directory.path);
    await _remove(_directory);
  }

  // 进程意外退出或系统临时占用文件时，下次打开再清理遗留副本。
  static Future<void> _clearAbandoned(Directory root) async {
    final cutoff = DateTime.now().subtract(const Duration(days: 1));
    await for (final entry in root.list(followLinks: false)) {
      if (entry is Directory &&
          p.basename(entry.path).startsWith(_prefix) &&
          !_active.contains(entry.path) &&
          (await entry.stat()).modified.isBefore(cutoff)) {
        await _remove(entry);
      }
    }
  }

  static Future<void> _remove(Directory directory) async {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // Windows 的原生呈现器可能仍持有文件。只回收会话自己创建的目录。
    }
  }
}
