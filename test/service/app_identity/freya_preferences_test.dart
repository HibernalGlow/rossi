import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:zephyr/service/app_identity/freya_preferences.dart';
import 'package:zephyr/service/app_identity/freya_secrets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferencesStorePlatform originalStore;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    originalStore = SharedPreferencesStorePlatform.instance;
    resetFreyaPreferencesForTest();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(freyaStoreChannel, null);
    SharedPreferencesStorePlatform.instance = originalStore;
    resetFreyaPreferencesForTest();
  });

  test('falls back cleanly when Freya channel is missing on Android probe', () async {
    await installFreyaPreferencesBackendAsync(forceAndroid: true);
    expect(freyaAndroidStoreAvailable, isFalse);
    expect(SharedPreferencesStorePlatform.instance, isNot(isA<FreyaChannelPreferences>()));
  });

  test('coerces Double values stored as JSON ints and falls back on channel error', () async {
    final native = InMemorySharedPreferencesStore.withData({
      'flutter.local_only_check': 'kept-local',
      'flutter.desktop_window_w': 900,
    });
    SharedPreferencesStorePlatform.instance = native;

    var failReads = false;
    messenger.setMockMethodCallHandler(freyaStoreChannel, (call) async {
      switch (call.method) {
        case 'probe':
          return <String, Object?>{'available': true};
        case 'prefs.getAll':
          if (failReads) {
            throw PlatformException(code: 'FREYA_STORE', message: 'provider dead');
          }
          return <String, Object?>{
            'json': jsonEncode({
              'flutter.md3e.contrastLevel': {'t': 'Double', 'v': 0},
              'flutter.bookshelf_grid_columns': {'t': 'Int', 'v': 3},
              'flutter.desktop_window_w': {'t': 'Int', 'v': 123},
            }),
          };
        case 'secrets.get':
          throw PlatformException(code: 'FREYA_STORE', message: 'secret fail');
      }
      return null;
    });

    await installFreyaPreferencesBackendAsync(forceAndroid: true);
    expect(freyaAndroidStoreAvailable, isTrue);

    final store = SharedPreferencesStorePlatform.instance;
    expect(store, isA<FreyaChannelPreferences>());

    final prefs = await store.getAll();
    expect(prefs['flutter.md3e.contrastLevel'], isA<double>());
    expect(prefs['flutter.md3e.contrastLevel'], 0.0);
    expect(prefs['flutter.bookshelf_grid_columns'], 3);
    expect(prefs['flutter.desktop_window_w'], 900);

    expect(await const FreyaChannelSecrets().get('ocr_api_key'), isNull);

    // Once remote read throws, future reads fall back cleanly to native store.
    failReads = true;
    final fallbackPrefs = await store.getAll();
    expect(fallbackPrefs['flutter.desktop_window_w'], 900);
    expect(freyaAndroidStoreAvailable, isFalse);
  });

  test('probe timeout does not hang installFreyaPreferencesBackendAsync', () async {
    final native = InMemorySharedPreferencesStore.empty();
    SharedPreferencesStorePlatform.instance = native;
    final completer = Completer<Object?>();

    messenger.setMockMethodCallHandler(
      freyaStoreChannel,
      (call) => completer.future,
    );

    await expectLater(
      installFreyaPreferencesBackendAsync(forceAndroid: true),
      completes,
    );
    expect(freyaAndroidStoreAvailable, isFalse);
    if (!completer.isCompleted) completer.complete(null);
  });

  test('FreyaFilePreferences persists to config/prefs.json, unwraps typed entries, and isolates local keys', () async {
    final temp = await Directory.systemTemp.createTemp('freya-prefs-file-');
    addTearDown(() => temp.delete(recursive: true));

    final native = InMemorySharedPreferencesStore.withData({
      'flutter.desktop_window_w': 1280,
      'flutter.seed_reader_mode': 'scroll',
    });
    final prefsFile = File(p.join(temp.path, '.freya/projects/rossi/config/prefs.json'));
    final writer = FreyaFilePreferences(prefsFile, native: native);
    await writer.seedFromNativeIfMissing();

    // Seeded non-local keys, skipped local-only keys.
    expect(await prefsFile.exists(), isTrue);
    await writer.setValue('Int', 'flutter.columns', 4);
    await writer.setValue('StringList', 'flutter.tags', ['a', 'b']);
    await writer.setValue('Int', 'flutter.desktop_window_w', 1440);

    // Typed channel envelope inside prefs.json is also coerced properly.
    final raw = jsonDecode(await prefsFile.readAsString()) as Map<String, dynamic>;
    raw['flutter.contrast'] = {'t': 'Double', 'v': 0};
    await prefsFile.writeAsString(jsonEncode(raw));

    // Separate reader instance sees all persisted updates + local keys from native.
    final reader = FreyaFilePreferences(prefsFile, native: native);
    final all = await reader.getAll();
    expect(all['flutter.seed_reader_mode'], 'scroll');
    expect(all['flutter.columns'], 4);
    expect(all['flutter.tags'], ['a', 'b']);
    expect(all['flutter.desktop_window_w'], 1440);
    expect(all['flutter.contrast'], isA<double>());
    expect(all['flutter.contrast'], 0.0);

    await writer.remove('flutter.columns');
    expect((await reader.getAll()).containsKey('flutter.columns'), isFalse);

    await writer.clearWithParameters(
      ClearParameters(filter: PreferencesFilter(prefix: 'flutter.')),
    );
    expect(await reader.getAll(), isEmpty);
  });

  test('salvages a prefs.json left with a stale tail by a partial write', () async {
    final temp = await Directory.systemTemp.createTemp('freya-prefs-corrupt-');
    addTearDown(() => temp.delete(recursive: true));

    final prefsFile = File(p.join(temp.path, 'prefs.json'));
    // 完整对象后面挂着上一版残留尾巴：这正是启动时抛 FormatException 的形态。
    await prefsFile.writeAsString(
      '{"flutter.reader_text_indent":2,"flutter.keep":"kept"}'
      '"flutter.reader_text_indent":2,"flutter.reader_letter_spacing":0.2}',
    );

    final store = FreyaFilePreferences(
      prefsFile,
      native: InMemorySharedPreferencesStore.empty(),
    );

    final all = await store.getAll();
    expect(all['flutter.reader_text_indent'], 2);
    expect(all['flutter.keep'], 'kept');

    int backups() => temp
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('prefs.json.corrupt-'))
        .length;

    // 同一版损坏文件只备份一次，重复读不会再堆副本。
    await store.getAll();
    expect(backups(), 1);

    // 下一次写入把文件修回合法 JSON，且保留抢救回来的键。
    await store.setValue('Int', 'flutter.added', 1);
    final repaired = jsonDecode(await prefsFile.readAsString()) as Map;
    expect(repaired['flutter.keep'], 'kept');
    expect(repaired['flutter.added'], 1);
    expect(backups(), 1);
  });

  test('treats a prefs.json with a non-object root as empty instead of crashing', () async {
    final temp = await Directory.systemTemp.createTemp('freya-prefs-badroot-');
    addTearDown(() => temp.delete(recursive: true));

    final prefsFile = File(p.join(temp.path, 'prefs.json'));
    await prefsFile.writeAsString('[1,2,3]');

    final store = FreyaFilePreferences(
      prefsFile,
      native: InMemorySharedPreferencesStore.empty(),
    );
    expect(await store.getAll(), isEmpty);
  });

  test('serializes concurrent writes without tmp-file rename collisions', () async {
    final temp = await Directory.systemTemp.createTemp('freya-prefs-concurrent-');
    addTearDown(() => temp.delete(recursive: true));

    final prefsFile = File(p.join(temp.path, 'prefs.json'));
    final store = FreyaFilePreferences(
      prefsFile,
      native: InMemorySharedPreferencesStore.empty(),
    );

    await Future.wait([
      for (var i = 0; i < 20; i++)
        store.setValue('Int', 'flutter.concurrent_$i', i),
    ]);

    final reader = FreyaFilePreferences(
      prefsFile,
      native: InMemorySharedPreferencesStore.empty(),
    );
    final all = await reader.getAll();
    for (var i = 0; i < 20; i++) {
      expect(all['flutter.concurrent_$i'], i);
    }
    final leftovers = temp
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).contains('.tmp.'))
        .toList();
    expect(leftovers, isEmpty);
  });
}
