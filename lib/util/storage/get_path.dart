import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/app_identity/identity_paths.dart';
import 'package:zephyr/util/ohos/platform.dart';

// 内部目录统一走 path_provider；OHOS 实现在
// lib/util/ohos/path_provider.dart（support=应用 files，cache=临时目录），
// 因此下面的通用分支无需再按 OHOS 复制一份。

// =========================================================
// 平台策略判断
// =========================================================

/// 是否采用“便携式/绿色版”路径策略
bool get _isPortableStrategy => Platform.isWindows;

/// 是否为需要遵循 XDG 或沙盒规范的桌面系统
bool get _isStandardDesktop => Platform.isLinux || Platform.isMacOS;

// =========================================================
// 核心路径获取
// =========================================================

/// 获取应用“逻辑”根目录
Future<String> getAppDirectory() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.projectRoot != null) {
    return snap.projectRoot!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) return freya;
  if (_isPortableStrategy) {
    // Windows: 保持原样 (exe 所在目录)
    return p.dirname(Platform.resolvedExecutable);
  } else if (Platform.isAndroid) {
    // Android: ⚠️ 严禁修改，维持旧逻辑
    final Directory tempDir = await getApplicationSupportDirectory();
    return p.normalize(p.join(tempDir.path, '..'));
  } else {
    // Linux/macOS:
    // macOS: ~/Library/Application Support/com.example.app/
    // Linux: ~/.local/share/com.example.app/
    return applicationDataRoot();
  }
}

/// 获取数据库路径
Future<String> getDbPath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.databaseDir != null) {
    await _ensureDirExists(snap.databaseDir!);
    return snap.databaseDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'database');
    await _ensureDirExists(path);
    return path;
  }

  String dbDirPath;

  if (_isPortableStrategy) {
    dbDirPath = p.join(await applicationDataRoot(), 'db');
  } else if (Platform.isAndroid) {
    // Android: ⚠️ 严禁修改
    final appDir = await getAppDirectory();
    dbDirPath = p.join(appDir, "app_flutter");
  } else {
    // Linux/macOS: 放在 AppSupport/db 下，符合规范
    final appDir = await getAppDirectory();
    dbDirPath = p.join(appDir, "db");
  }

  await _ensureDirExists(dbDirPath);
  return dbDirPath;
}

/// 获取文件存储路径（`.freya/projects/rossi/library/`）
Future<String> getFilePath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.libraryDir != null) {
    await _ensureDirExists(snap.libraryDir!);
    return snap.libraryDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'library');
    await _ensureDirExists(path);
    return path;
  }

  String path;
  if (_isPortableStrategy) {
    path = p.join(await applicationDataRoot(), 'files');
  } else {
    final appDir = await getAppDirectory();
    path = p.join(appDir, "files");
  }

  await _ensureDirExists(path);
  return path;
}

/// 获取插件与字节码目录（`.freya/projects/rossi/plugins/bytecode/`）
Future<String> getPluginBytecodePath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.pluginsDir != null) {
    final path = p.join(snap.pluginsDir!, 'bytecode');
    await _ensureDirExists(path);
    return path;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'plugins', 'bytecode');
    await _ensureDirExists(path);
    return path;
  }
  final path = p.join(await getFilePath(), 'plugin_bytecode');
  await _ensureDirExists(path);
  return path;
}

/// 获取全局共享模型目录（`.freya/shared/models/`）
Future<String> getSharedModelsPath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.sharedModelsDir != null) {
    await _ensureDirExists(snap.sharedModelsDir!);
    return snap.sharedModelsDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(p.dirname(p.dirname(freya)), 'shared', 'models');
    await _ensureDirExists(path);
    return path;
  }
  return getFilePath();
}

/// 获取 Rossi 专属模型目录（`.freya/projects/rossi/models/`）
Future<String> getRossiModelsPath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.modelsDir != null) {
    await _ensureDirExists(snap.modelsDir!);
    return snap.modelsDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'models');
    await _ensureDirExists(path);
    return path;
  }
  return getFilePath();
}

/// 获取 Rossi 配置目录（`.freya/projects/rossi/config/`）
Future<String> getRossiConfigPath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.configDir != null) {
    await _ensureDirExists(snap.configDir!);
    return snap.configDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'config');
    await _ensureDirExists(path);
    return path;
  }
  return applicationDataRoot();
}

/// 获取 Rust 侧设置库（`SettingsDb`）的路径。
///
/// 名字沿用 mImageViewer 的 `settings.db`：那个 SQLite 后端就是从这里搬过来的
/// （见 `rust/wulfperl/src/settings_db.rs` 的头注释），文件管理器的目录级视图状态
/// 就存在它的 `file_manager_view_states` 表里。
///
/// 为什么由 Dart 给路径而不是 Rust 自己猜：Windows 便携版、Android 的 AppSupport 回退
/// 都是这套目录策略的一部分，Rust 侧不该复制一份。
Future<String> getSettingsDbPath() async =>
    p.join(await getDbPath(), 'settings.db');

String? _preparedSettingsDbPath;

/// 在启动期解析并缓存设置库路径（与 ObjectBox 同一次 IO 窗口）。
///
/// 为什么不留给用它的那个组件现取：`getDbPath()` 要走 `path_provider` 的平台通道，
/// 而用它的卡片是在 `initState` 里起会话的 —— 那次通道往返一旦不回来，首屏就一直停在
/// 加载态（widget 测试的 fake-async 里正是如此）。路径策略是启动期的事，解析一次即可。
Future<void> prepareSettingsDbPath() async {
  try {
    _preparedSettingsDbPath = await getSettingsDbPath();
  } catch (error) {
    // 解析失败＝本次运行不记忆目录视图，而不是让依赖它的界面起不来。
    debugPrint('设置库路径解析失败，本次运行不落盘目录视图：$error');
  }
}

/// 启动期解析好的设置库路径；未解析或解析失败时为 `null`（＝这次不记忆）。
String? get preparedSettingsDbPath => _preparedSettingsDbPath;

/// 测试专用：绕开平台通道直接注入路径。
@visibleForTesting
set preparedSettingsDbPathForTests(String? path) =>
    _preparedSettingsDbPath = path;

/// 获取缓存路径
/// 仅测试用：覆盖 [getCachePath] 的返回路径，避免单测污染真实临时目录。
String? debugCacheRootPath;

Future<String> getCachePath() async {
  final override = debugCacheRootPath?.trim() ?? '';
  if (override.isNotEmpty) return override;
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.cacheDir != null) {
    await _ensureDirExists(snap.cacheDir!);
    return snap.cacheDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'cache');
    await _ensureDirExists(path);
    return path;
  }
  if (_isPortableStrategy) {
    final path = p.join(await applicationDataRoot(), 'cache');
    await _ensureDirExists(path);
    return path;
  } else if (_isStandardDesktop) {
    // macOS/Linux: 使用官方 API 获取专属缓存目录
    // macOS -> ~/Library/Caches/bundle_id
    // Linux -> ~/.cache/bundle_id
    // 避免使用 AppSupport 导致被 Time Machine 备份
    final cacheDir = await getApplicationCacheDirectory();
    await _ensureDirExists(cacheDir.path);
    return cacheDir.path;
  } else {
    // Android/iOS: 使用系统缓存目录
    final tempDir = await getTemporaryDirectory();
    return tempDir.path;
  }
}

/// 测试用：非空时覆盖下载根目录，避免测试写入真实应用目录。
String? debugDownloadRootPath;

/// 获取应用内部下载路径
Future<String> getDownloadPath() async {
  final override = debugDownloadRootPath?.trim() ?? '';
  if (override.isNotEmpty) {
    await _ensureDirExists(override);
    return override;
  }
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.downloadsDir != null) {
    await _ensureDirExists(snap.downloadsDir!);
    return snap.downloadsDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(freya, 'downloads');
    await _ensureDirExists(path);
    return path;
  }
  final fileDir = await getFilePath();
  final downloadPath = p.join(fileDir, "downloads");
  await _ensureDirExists(downloadPath);
  return downloadPath;
}

/// 获取日志文件路径
Future<File> getLogPath() async {
  final logDirPath = await getLogDirectoryPath();

  final logFile = File(p.join(logDirPath, "breeze.log"));
  if (!await logFile.exists()) {
    await logFile.create();
  }
  return logFile;
}

/// 获取日志目录；未捕获异常日志也放在这里。
Future<String> getLogDirectoryPath() async {
  final snap = currentFreyaRossiSnapshot;
  if (snap != null && snap.isActive && snap.logsDir != null) {
    await _ensureDirExists(snap.logsDir!);
    return snap.logsDir!;
  }
  final freya = await activeFreyaRossiRoot();
  if (freya != null) {
    final path = p.join(p.dirname(p.dirname(freya)), 'logs', 'rossi');
    await _ensureDirExists(path);
    return path;
  }

  String logDirPath;

  if (_isPortableStrategy) {
    logDirPath = p.join(await applicationDataRoot(), 'log');
  } else if (Platform.isAndroid) {
    final docDir = await getApplicationDocumentsDirectory();
    logDirPath = p.join(docDir.path, 'log');
  } else {
    // macOS/Linux/OHOS: AppSupport/log 是安全的做法。
    final appDir = await getAppDirectory();
    logDirPath = p.join(appDir, 'log');
  }

  await _ensureDirExists(logDirPath);
  return logDirPath;
}

// =========================================================
// 用户导出/下载目录 (createDownloadDir)
// =========================================================

/// 创建/获取用户可见的公开下载目录
Future<String> createDownloadDir() async {
  if (isOhos) {
    // OHOS 没有可直接写入的公共 Downloads 路径；导出统一走
    // 缓存暂存 + saveFileToPicker，不能再回退到应用沙盒冒充“下载目录”。
    throw UnsupportedError(
      'OHOS has no public downloads directory; use saveFileToPicker instead',
    );
  }
  try {
    // 1. Desktop (Windows/Linux/macOS)
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final downloadDir = await getDownloadsDirectory();
      if (downloadDir != null) {
        final path = p.join(downloadDir.path, appDisplayName);
        await _ensureDirExists(path);
        return path;
      }

      // 回退逻辑：避免强解包导致异常
      final home =
          Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
      if (home != null && home.isNotEmpty) {
        return p.join(home, 'Downloads', appDisplayName);
      } else {
        // 如果实在获取不到 HOME 目录，回退到内部文件存储路径
        final fallbackDir = await getFilePath();
        return p.join(fallbackDir, 'Downloads', appDisplayName);
      }
    }

    // 2. Android
    if (Platform.isAndroid) {
      const String standardPath = "/storage/emulated/0/Download";
      final String savePath = p.join(standardPath, appDisplayName);

      try {
        await _ensureDirExists(savePath);
        return savePath;
      } catch (e) {
        final externalDir = await getExternalStorageDirectory();
        if (externalDir != null) {
          return externalDir.path;
        }
        rethrow;
      }
    }

    // 3. iOS
    final docDir = await getApplicationDocumentsDirectory();
    return docDir.path;
  } catch (e) {
    logger.e('Create download dir failed: $e');
    rethrow;
  }
}

// =========================================================
// 辅助方法
// =========================================================

Future<void> _ensureDirExists(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
}
