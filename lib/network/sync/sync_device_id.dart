import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/src/rust/api/freya_sync.dart';
import 'package:zephyr/src/rust/api/sync_device.dart' as rust_sync;

const String _prefsKey = 'sync.device_id';

String? _cachedDeviceId;

/// Freya 激活时以共享身份为准；首次可沿用已有的私有设备 ID。
/// 未激活时维持原有 SharedPreferences 行为。
Future<void> ensureSyncDeviceId() async {
  final prefs = await SharedPreferences.getInstance();
  final legacy = prefs.getString(_prefsKey);
  final candidate = (legacy == null || legacy.isEmpty)
      ? const Uuid().v4()
      : legacy;
  final root = await activeFreyaRossiConfigRoot();
  final id = root == null
      ? candidate
      : await resolveFreyaSyncDeviceId(root: root, candidate: candidate);
  if (root == null && id != legacy) await prefs.setString(_prefsKey, id);
  _cachedDeviceId = id;
  rust_sync.setSyncDeviceId(id: id);
}

/// 同步获取设备 ID。
///
/// 当前 isolate 没有缓存时从 Rust 侧进程级缓存读取；都取不到时返回占位值
/// `device_default`。
String get syncDeviceId {
  final cached = _cachedDeviceId;
  if (cached != null && cached.isNotEmpty) return cached;

  final fromRust = rust_sync.syncDeviceId();
  if (fromRust != null && fromRust.isNotEmpty) {
    _cachedDeviceId = fromRust;
    return fromRust;
  }
  return 'device_default';
}

/// 直接设置当前 isolate 的 Dart 侧缓存。用于测试，不会写入 Rust 侧缓存。
set syncDeviceId(String value) {
  _cachedDeviceId = value;
}
