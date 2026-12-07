import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/app_identity/freya_preferences.dart';

/// 两个入口共用的密钥存储。空值即删除。
abstract interface class FreyaSecretStore {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
}

/// 入口：`.freya` 激活时直走 `projects/rossi/config/secrets.json`；
/// 仅在 Android 未授予外部共享权限时回退 Rossi Provider，其余回退本机存储。
abstract final class FreyaSecrets {
  static FreyaSecretStore? _instance;
  static bool _resolved = false;

  @visibleForTesting
  static void resetForTest() {
    _instance = null;
    _resolved = false;
  }

  static FreyaSecretStore? get instance {
    if (_resolved) return _instance;
    final configRoot = activeFreyaRossiConfigRootSync();
    if (configRoot != null) {
      _instance = FreyaFileSecrets(File(p.join(configRoot, 'secrets.json')));
    } else if (Platform.isAndroid && freyaAndroidStoreAvailable) {
      _instance = const FreyaChannelSecrets();
    }
    _resolved = true;
    return _instance;
  }
}

/// Android 回退：经 `com.hibernalglow.freya/store` 通道读写，密钥落在 Rossi 私有目录。
final class FreyaChannelSecrets implements FreyaSecretStore {
  const FreyaChannelSecrets();

  static const Duration _timeout = Duration(seconds: 3);

  @override
  Future<String?> get(String key) async {
    try {
      final r = await freyaStoreChannel
          .invokeMapMethod<String, dynamic>('secrets.get', {'key': key})
          .timeout(_timeout);
      return r?['value'] as String?;
    } on TimeoutException catch (e) {
      debugPrint('Freya secret get timed out ($key): $e');
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Freya secret get failed ($key): ${e.message}');
      return null;
    }
  }

  @override
  Future<void> set(String key, String value) async {
    try {
      await freyaStoreChannel
          .invokeMethod('secrets.set', {'key': key, 'value': value})
          .timeout(_timeout);
    } on TimeoutException catch (e) {
      debugPrint('Freya secret set timed out ($key): $e');
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      debugPrint('Freya secret set failed ($key): ${e.message}');
    }
  }
}

/// 文件存储：Freya 共享根下的 `projects/rossi/config/secrets.json`（桌面/iOS 0600）。
final class FreyaFileSecrets implements FreyaSecretStore {
  FreyaFileSecrets(this.file);

  final File file;

  Future<T> _locked<T>(FileLock mode, Future<T> Function() body) async {
    await file.parent.create(recursive: true);
    RandomAccessFile? raf;
    try {
      raf = await File('${file.path}.lock').open(mode: FileMode.append);
      try {
        await raf.lock(mode);
      } on FileSystemException {
        // Android FUSE 不支持 POSIX 文件锁时跳过锁，依赖原子 rename。
      }
      return await body();
    } finally {
      await raf?.close();
    }
  }

  Future<Map<String, String>> _read() async {
    if (!await file.exists()) return {};
    final decoded = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return {for (final e in decoded.entries) e.key: e.value as String};
  }

  @override
  Future<String?> get(String key) =>
      _locked(FileLock.blockingShared, () async => (await _read())[key]);

  /// 先建空文件并收紧权限，再写入内容，避免密钥短暂以默认权限落盘。
  @override
  Future<void> set(String key, String value) =>
      _locked(FileLock.blockingExclusive, () async {
        final data = await _read();
        if (value.isEmpty) {
          data.remove(key);
        } else {
          data[key] = value;
        }
        final tmp = File('${file.path}.tmp.$pid');
        await tmp.writeAsString('', flush: true);
        await _restrict(tmp);
        await tmp.writeAsString(jsonEncode(data), flush: true);
        await tmp.rename(file.path);
      });

  static Future<void> _restrict(File f) async {
    if (Platform.isWindows || Platform.isAndroid) return;
    final r = await Process.run('chmod', ['600', f.path]);
    if (r.exitCode != 0) {
      throw FileSystemException('chmod 600 failed: ${r.stderr}', f.path);
    }
  }
}
