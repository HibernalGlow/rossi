import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';

/// 留在各入口本机（NSUserDefaults 等）的外壳专属键与密钥，不进共享文件。
const List<String> _localKeyPrefixes = [
  'flutter.desktop_window_',
  'flutter.desktop_close_behavior',
  'flutter_local_notifications',
  'flutter.ocr_api_key',
  'flutter.ptilo_rossi_reader_profile_v1',
];

bool isFreyaLocalOnlyKey(String key) =>
    _localKeyPrefixes.any((prefix) => key.startsWith(prefix));

bool _installed = false;

/// 幂等、同步。Freya 未激活时什么都不做；必须早于首次
/// `SharedPreferences.getInstance()` 调用（该单例按进程只建一次）。
void installFreyaPreferencesBackend() {
  if (_installed) return;
  final configRoot = activeFreyaRossiConfigRootSync();
  if (configRoot == null) return;
  final native = SharedPreferencesStorePlatform.instance;
  SharedPreferencesStorePlatform.instance = FreyaFilePreferences(
    File(p.join(configRoot, 'prefs.json')),
    native: native,
  );
  _installed = true;
}

/// Android 宿主通道：Venire 侧转发到 Rossi 的 FreyaStoreProvider（权限未授予时的回退）。
const MethodChannel freyaStoreChannel = MethodChannel('com.hibernalglow.freya/store');

/// Android 上 Provider 探测成功后为 true，[FreyaSecrets] 据此选择通道实现。
bool freyaAndroidStoreAvailable = false;

const Duration _freyaProbeTimeout = Duration(seconds: 2);
const Duration _freyaCallTimeout = Duration(seconds: 3);

@visibleForTesting
void resetFreyaPreferencesForTest() {
  _installed = false;
  freyaAndroidStoreAvailable = false;
}

/// 异步版本：先通过 Rust `freya_core` 检测/迁移 `.freya/projects/rossi/`，
/// 激活则直读直写 `projects/rossi/config/prefs.json`；否则在 Android 上探测
/// Rossi ContentProvider 回退。必须在 runApp 及首次 `SharedPreferences.getInstance()` 之前 await。
Future<void> installFreyaPreferencesBackendAsync({
  @visibleForTesting bool forceAndroid = false,
  bool registerVenire = false,
}) async {
  if (_installed) return;
  await prepareFreyaRossiStorage(registerVenire: registerVenire);
  final configRoot = await activeFreyaRossiConfigRoot();
  if (configRoot != null) {
    final native = SharedPreferencesStorePlatform.instance;
    final fileBackend = FreyaFilePreferences(
      File(p.join(configRoot, 'prefs.json')),
      native: native,
    );
    await fileBackend.seedFromNativeIfMissing();
    SharedPreferencesStorePlatform.instance = fileBackend;
    _installed = true;
    return;
  }

  if (!forceAndroid && !Platform.isAndroid) {
    installFreyaPreferencesBackend();
    return;
  }
  Map<String, dynamic>? probe;
  try {
    probe = await freyaStoreChannel
        .invokeMapMethod<String, dynamic>('probe')
        .timeout(_freyaProbeTimeout);
  } on MissingPluginException {
    return; // 宿主未注册通道（如 Rossi 独立版尚未接入）：保持本机存储。
  } on TimeoutException {
    debugPrint('Freya store probe timed out; using local preferences.');
    return;
  } on PlatformException catch (e) {
    debugPrint('Freya store probe failed: ${e.message}');
    return;
  }
  if (probe?['available'] != true) {
    debugPrint('Freya store unavailable: ${probe?['reason']}');
    return;
  }
  final native = SharedPreferencesStorePlatform.instance;
  SharedPreferencesStorePlatform.instance = FreyaChannelPreferences(native: native);
  freyaAndroidStoreAvailable = true;
  _installed = true;
}

/// Android 通道后端：值以 `{key: {"t": valueType, "v": value}}` 存在 Rossi 私有目录。
class FreyaChannelPreferences extends SharedPreferencesStorePlatform {
  FreyaChannelPreferences({required this.native});

  final SharedPreferencesStorePlatform native;
  static const String _defaultPrefix = 'flutter.';
  bool _remoteUnavailable = false;

  static Object? _decodeEntry(Object? rawEntry) {
    if (rawEntry is! Map) return null;
    final valueType = rawEntry['t'];
    final value = rawEntry['v'];
    if (value == null) return null;
    switch (valueType) {
      case 'Double':
        return value is num ? value.toDouble() : null;
      case 'Int':
        return value is num ? value.toInt() : null;
      case 'Bool':
        return value is bool ? value : null;
      case 'String':
        return value is String ? value : '$value';
      case 'StringList':
        return value is List ? value.map((e) => '$e').toList() : null;
      default:
        return value is List ? value.cast<String>() : value;
    }
  }

  Future<Map<String, Object>> _all() async {
    final raw = await freyaStoreChannel
        .invokeMapMethod<String, dynamic>('prefs.getAll')
        .timeout(_freyaCallTimeout);
    final decoded = jsonDecode(raw?['json'] as String? ?? '{}');
    if (decoded is! Map<String, dynamic>) return const {};
    final out = <String, Object>{};
    for (final e in decoded.entries) {
      final parsed = _decodeEntry(e.value);
      if (parsed != null) out[e.key] = parsed;
    }
    return out;
  }

  Future<T> _remoteOrNative<T>(
    Future<T> Function() remote,
    Future<T> Function() fallback,
  ) async {
    if (_remoteUnavailable) return fallback();
    try {
      return await remote();
    } on TimeoutException catch (e) {
      debugPrint('Freya store channel timed out; falling back to local: $e');
    } on MissingPluginException catch (e) {
      debugPrint('Freya store channel missing; falling back to local: $e');
    } on PlatformException catch (e) {
      debugPrint('Freya store channel failed; falling back to local: ${e.message}');
    } on FormatException catch (e) {
      debugPrint('Freya store payload invalid; falling back to local: $e');
    }
    _remoteUnavailable = true;
    freyaAndroidStoreAvailable = false;
    return fallback();
  }

  bool _matches(String key, PreferencesFilter filter) =>
      key.startsWith(filter.prefix) &&
      (filter.allowList == null || filter.allowList!.contains(key));

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (isFreyaLocalOnlyKey(key)) return native.setValue(valueType, key, value);
    return _remoteOrNative(
      () async {
        await freyaStoreChannel.invokeMethod('prefs.set', {
          'key': key,
          'json': jsonEncode({'t': valueType, 'v': value}),
        }).timeout(_freyaCallTimeout);
        return true;
      },
      () => native.setValue(valueType, key, value),
    );
  }

  @override
  Future<bool> remove(String key) async {
    if (isFreyaLocalOnlyKey(key)) return native.remove(key);
    return _remoteOrNative(
      () async {
        await freyaStoreChannel
            .invokeMethod('prefs.remove', {'key': key})
            .timeout(_freyaCallTimeout);
        return true;
      },
      () => native.remove(key),
    );
  }

  @override
  Future<bool> clear() => clearWithParameters(
        ClearParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  @override
  Future<bool> clearWithPrefix(String prefix) => clearWithParameters(
        ClearParameters(filter: PreferencesFilter(prefix: prefix)),
      );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) async {
    final filter = parameters.filter;
    final local = await native.getAllWithParameters(GetAllParameters(filter: filter));
    for (final key in local.keys.where(isFreyaLocalOnlyKey)) {
      await native.remove(key);
    }
    return _remoteOrNative(
      () async {
        final keys = (await _all()).keys.where((k) => _matches(k, filter)).toList();
        if (keys.isNotEmpty) {
          await freyaStoreChannel
              .invokeMethod('prefs.removeKeys', {'keys': keys})
              .timeout(_freyaCallTimeout);
        }
        return true;
      },
      () => native.clearWithParameters(parameters),
    );
  }

  @override
  Future<Map<String, Object>> getAll() => getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  @override
  Future<Map<String, Object>> getAllWithPrefix(String prefix) =>
      getAllWithParameters(GetAllParameters(filter: PreferencesFilter(prefix: prefix)));

  @override
  Future<Map<String, Object>> getAllWithParameters(GetAllParameters parameters) async {
    final filter = parameters.filter;
    final local = await native.getAllWithParameters(parameters);
    if (_remoteUnavailable) return local;
    final shared = await _remoteOrNative<Map<String, Object>?>(
      _all,
      () async => null,
    );
    if (shared == null) return local;
    final result = <String, Object>{
      for (final e in shared.entries)
        if (!isFreyaLocalOnlyKey(e.key) && _matches(e.key, filter)) e.key: e.value,
    };
    for (final e in local.entries) {
      if (isFreyaLocalOnlyKey(e.key)) result[e.key] = e.value;
    }
    return result;
  }
}

/// Freya 共享根下的文件后端：两个入口读写同一份 `projects/rossi/config/prefs.json`。
class FreyaFilePreferences extends SharedPreferencesStorePlatform {
  FreyaFilePreferences(this.file, {required this.native});

  final File file;
  final SharedPreferencesStorePlatform native;
  static const String _defaultPrefix = 'flutter.';

  Map<String, Object> _cache = {};
  DateTime? _stamp;

  File get _lockFile => File('${file.path}.lock');

  Future<void> seedFromNativeIfMissing() async {
    if (await file.exists()) return;
    try {
      final existing = await native.getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );
      final toSeed = <String, Object>{
        for (final entry in existing.entries)
          if (!isFreyaLocalOnlyKey(entry.key)) entry.key: entry.value,
      };
      if (toSeed.isEmpty) return;
      await _mutate((data) {
        for (final entry in toSeed.entries) {
          data.putIfAbsent(entry.key, () => entry.value);
        }
      });
    } catch (e) {
      debugPrint('FreyaFilePreferences seed skipped: $e');
    }
  }

  Future<T> _withLock<T>(FileLock mode, Future<T> Function() body) async {
    await file.parent.create(recursive: true);
    RandomAccessFile? raf;
    try {
      raf = await _lockFile.open(mode: FileMode.append);
      try {
        await raf.lock(mode);
      } on FileSystemException {
        // 部分 Android FUSE 内核不支持 flock，退回无锁原子重命名写盘。
      }
      return await body();
    } finally {
      await raf?.close();
    }
  }

  Future<void> _reloadIfChanged() async {
    if (!await file.exists()) {
      _cache = {};
      _stamp = null;
      return;
    }
    final stamp = await file.lastModified();
    if (_stamp == stamp) return;
    final decoded = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final parsed = <String, Object>{};
    for (final e in decoded.entries) {
      final raw = e.value;
      if (raw == null) continue;
      if (raw is Map) {
        final unwrapped = FreyaChannelPreferences._decodeEntry(raw);
        if (unwrapped != null) parsed[e.key] = unwrapped;
      } else if (raw is List) {
        parsed[e.key] = raw.map((item) => '$item').toList();
      } else {
        parsed[e.key] = raw as Object;
      }
    }
    _cache = parsed;
    _stamp = stamp;
  }

  Future<Map<String, Object>> _snapshot() =>
      _withLock(FileLock.blockingShared, () async {
        await _reloadIfChanged();
        return Map.of(_cache);
      });

  Future<bool> _mutate(void Function(Map<String, Object> data) change) =>
      _withLock(FileLock.blockingExclusive, () async {
        _stamp = null; // 写前强制读盘，避免覆盖另一入口的修改。
        await _reloadIfChanged();
        change(_cache);
        await file.parent.create(recursive: true);
        final tmp = File('${file.path}.tmp.$pid');
        await tmp.writeAsString(jsonEncode(_cache), flush: true);
        await tmp.rename(file.path);
        _stamp = await file.lastModified();
        return true;
      });

  bool _matches(String key, PreferencesFilter filter) =>
      key.startsWith(filter.prefix) &&
      (filter.allowList == null || filter.allowList!.contains(key));

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (isFreyaLocalOnlyKey(key)) return native.setValue(valueType, key, value);
    return _mutate((data) => data[key] = value);
  }

  @override
  Future<bool> remove(String key) {
    if (isFreyaLocalOnlyKey(key)) return native.remove(key);
    return _mutate((data) => data.remove(key));
  }

  @override
  Future<bool> clear() => clearWithParameters(
        ClearParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  @override
  Future<bool> clearWithPrefix(String prefix) => clearWithParameters(
        ClearParameters(filter: PreferencesFilter(prefix: prefix)),
      );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) async {
    final filter = parameters.filter;
    final local = await native.getAllWithParameters(
      GetAllParameters(filter: filter),
    );
    for (final key in local.keys.where(isFreyaLocalOnlyKey)) {
      await native.remove(key);
    }
    return _mutate(
      (data) => data.removeWhere((key, _) => _matches(key, filter)),
    );
  }

  @override
  Future<Map<String, Object>> getAll() => getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  @override
  Future<Map<String, Object>> getAllWithPrefix(String prefix) =>
      getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: prefix)),
      );

  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) async {
    final filter = parameters.filter;
    final shared = await _snapshot();
    final result = <String, Object>{
      for (final e in shared.entries)
        if (!isFreyaLocalOnlyKey(e.key) && _matches(e.key, filter)) e.key: e.value,
    };
    final local = await native.getAllWithParameters(parameters);
    for (final e in local.entries) {
      if (isFreyaLocalOnlyKey(e.key)) result[e.key] = e.value;
    }
    return result;
  }
}
