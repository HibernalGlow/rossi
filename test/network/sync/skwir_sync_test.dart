import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/network/sync/sync_service.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/src/rust/api/freya_sync.dart';
import 'package:zephyr/src/rust/frb_generated.dart';

class _Lease implements FreyaSyncLease {
  final requests = <String?>[];
  String? meta;

  @override
  Future<String?> readSettingsMeta() async => meta;

  @override
  Future<void> writeSettingsMeta({required String json}) async {
    meta = json;
  }

  @override
  Future<String?> syncSkwir({String? remote}) async {
    requests.add(remote);
    return jsonEncode({
      'version': 1,
      'updatedAt': remote == null ? 200 : 400,
      'records': [],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _data = {'version': 1, 'updatedAt': 300, 'records': []};

Future<Map<String, dynamic>> _merge(
  _Lease? lease, {
  bool enabled = true,
  bool hasRemote = true,
}) async {
  final result = await mergeSyncSettingsForTest(
    local: const GlobalSettingState().copyWith(
      syncSetting: SyncSettingState(
        syncSettings: enabled,
        syncPlugins: false,
        settingsSyncTime: 100,
      ),
    ),
    lease: lease,
    remotePayload: {
      'schemaVersion': 'v3',
      'blocks': {
        if (hasRemote) 'skwir': {'updatedAt': 300, 'data': _data},
      },
    },
    remoteFallbackSyncTime: 300,
  );
  expect(result.payload['settingItems'] as Map, isNot(contains('skwir')));
  return result.payload['blocks'] as Map<String, dynamic>;
}

void main() {
  setUp(() {
    LocalPreferenceStore.resetForTest();
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('原生桥接在租约结束后拒绝访问 Skwir 文件', () async {
    final library = switch (Platform.operatingSystem) {
      'macos' => 'libwindcore.dylib',
      'windows' => 'windcore.dll',
      _ => 'libwindcore.so',
    };
    final asset = p.join(
      'build',
      'native_assets',
      Platform.operatingSystem,
      library,
    );
    await RustLib.init(
      externalLibrary: File(asset).existsSync()
          ? ExternalLibrary.open(asset)
          : null,
    );
    final root = await Directory.systemTemp.createTemp('skwir-lease-');
    addTearDown(() => root.delete(recursive: true));
    final lease = (await tryBeginFreyaSync(root: root.path))!;
    addTearDown(lease.dispose);
    await lease.finish();
    await expectLater(
      lease.syncSkwir(),
      throwsA(
        predicate<Object>(
          (error) => error.toString().contains('Freya sync lease closed'),
        ),
      ),
    );
  });

  test('桌面首次上传保留本机块，云端已有时由租约合并', () async {
    final lease = _Lease();
    expect((await _merge(lease, hasRemote: false))['skwir']['updatedAt'], 200);
    expect(lease.requests, [null]);
    final blocks = await _merge(lease);
    expect(lease.requests.length, 3);
    expect(jsonDecode(lease.requests.last!), _data);
    expect(blocks['skwir']['updatedAt'], 400);
    expect(blocks['skwir']['data']['updatedAt'], 400);
    expect(jsonDecode(lease.meta!), contains('skwir'));
  });

  test('无租约、关闭设置同步或移动端保留云端块，不访问桌面文件', () async {
    final lease = _Lease();
    expect((await _merge(null))['skwir']['data'], _data);
    expect((await _merge(lease, enabled: false))['skwir']['data'], _data);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect((await _merge(lease))['skwir']['data'], _data);
    expect(lease.requests, isEmpty);
  });
}
