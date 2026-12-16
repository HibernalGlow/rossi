import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';

/// 运行模式：设备本地持久化、Web 强制服务端模式、启动解析。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppClientModeStore.debugReset();
  });

  tearDown(AppClientModeStore.debugReset);

  group('resolveAppClientMode', () {
    test('Web 恒为服务端模式', () {
      expect(
        resolveAppClientMode(isWeb: true, stored: AppClientMode.local),
        AppClientMode.server,
      );
      expect(
        resolveAppClientMode(isWeb: true, stored: AppClientMode.server),
        AppClientMode.server,
      );
    });

    test('原生按已保存的值', () {
      expect(
        resolveAppClientMode(isWeb: false, stored: AppClientMode.local),
        AppClientMode.local,
      );
      expect(
        resolveAppClientMode(isWeb: false, stored: AppClientMode.server),
        AppClientMode.server,
      );
    });
  });

  group('shouldExposeClientServerEntry', () {
    test('原生非开发模式默认隐藏，开发模式、Web 与已处服务端模式保留', () {
      expect(
        shouldExposeClientServerEntry(
          isDebug: false,
          isWeb: false,
          isServerMode: false,
        ),
        isFalse,
      );
      expect(
        shouldExposeClientServerEntry(
          isDebug: true,
          isWeb: false,
          isServerMode: false,
        ),
        isTrue,
      );
      expect(
        shouldExposeClientServerEntry(
          isDebug: false,
          isWeb: true,
          isServerMode: false,
        ),
        isTrue,
      );
      expect(
        shouldExposeClientServerEntry(
          isDebug: false,
          isWeb: false,
          isServerMode: true,
        ),
        isTrue,
      );
    });
  });

  group('AppClientMode 存储值', () {
    test('只把 server 读成服务端模式，其余一律 local', () {
      expect(AppClientMode.fromStorage('server'), AppClientMode.server);
      expect(AppClientMode.fromStorage('local'), AppClientMode.local);
      expect(AppClientMode.fromStorage(null), AppClientMode.local);
      expect(AppClientMode.fromStorage(''), AppClientMode.local);
      expect(AppClientMode.fromStorage('garbage'), AppClientMode.local);
      expect(AppClientMode.server.storageValue, 'server');
    });
  });

  group('AppClientModeStore', () {
    test('默认是纯本地模式且没有地址', () async {
      final setting = await AppClientModeStore.load();
      expect(setting.mode, AppClientMode.local);
      expect(setting.serverUrl, '');
      expect(AppClientModeStore.isLocalMode, isTrue);
      expect(AppClientModeStore.isServerMode, isFalse);
    });

    test('保存后读回，模式与地址都落盘', () async {
      await AppClientModeStore.save(
        const AppClientSetting(
          mode: AppClientMode.server,
          serverUrl: 'nas.local:9000/',
        ),
      );
      // 清掉进程缓存，确认真的从 SharedPreferences 读回来。
      AppClientModeStore.debugReset();
      final setting = await AppClientModeStore.load();
      expect(setting.mode, AppClientMode.server);
      expect(setting.serverUrl, 'http://nas.local:9000');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kAppClientModePreferenceKey), 'server');
      expect(prefs.getString(kServerUrlPreferenceKey), 'http://nas.local:9000');
    });

    test('切回本地模式时清掉模式键，但保留地址供下次使用', () async {
      await AppClientModeStore.save(
        const AppClientSetting(
          mode: AppClientMode.server,
          serverUrl: 'http://a.b:8080',
        ),
      );
      await AppClientModeStore.switchMode(AppClientMode.local);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kAppClientModePreferenceKey), isNull);
      expect(prefs.getString(kServerUrlPreferenceKey), 'http://a.b:8080');
      expect(AppClientModeStore.isLocalMode, isTrue);
    });

    test('保存空地址等于清除地址', () async {
      await AppClientModeStore.save(
        const AppClientSetting(
          mode: AppClientMode.server,
          serverUrl: 'http://a.b:8080',
        ),
      );
      await AppClientModeStore.saveServerUrl('   ');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kServerUrlPreferenceKey), isNull);
      expect(AppClientModeStore.serverUrl, '');
      // 模式不受影响。
      expect(AppClientModeStore.isServerMode, isTrue);
    });

    test('调试覆写不落盘，debugReset 恢复默认', () async {
      AppClientModeStore.debugOverride(
        mode: AppClientMode.server,
        serverUrl: 'a.b:1',
      );
      expect(AppClientModeStore.isServerMode, isTrue);
      expect(AppClientModeStore.serverUrl, 'http://a.b:1');

      AppClientModeStore.debugReset();
      expect(AppClientModeStore.isLocalMode, isTrue);
      expect(AppClientModeStore.isLoaded, isFalse);
    });
  });

  group('resolveAppClientBoot / saveServerUrl', () {
    test('原生默认纯本地且不带地址', () async {
      final boot = await resolveAppClientBoot();
      expect(boot.mode, AppClientMode.local);
      expect(boot.serverUrl, '');
      expect(boot.requiresServer, isFalse);
    });

    test('保存服务端模式后启动解析出地址', () async {
      await AppClientModeStore.save(
        const AppClientSetting(
          mode: AppClientMode.server,
          serverUrl: 'server.local:8080',
        ),
      );
      AppClientModeStore.debugReset();
      final boot = await resolveAppClientBoot();
      expect(boot.mode, AppClientMode.server);
      expect(boot.serverUrl, 'http://server.local:8080');
      expect(boot.requiresServer, isTrue);
    });

    test('本地模式下不暴露地址（避免误连）', () async {
      await AppClientModeStore.save(
        const AppClientSetting(
          mode: AppClientMode.local,
          serverUrl: 'http://a.b:8080',
        ),
      );
      final boot = await resolveAppClientBoot();
      expect(boot.mode, AppClientMode.local);
      expect(boot.serverUrl, '');
    });

    test('saveServerUrl 走同一份存储，readSavedServerUrl 读得到', () async {
      await saveServerUrl('  nas.local:9000/  ');
      expect(await readSavedServerUrl(), 'http://nas.local:9000');
      await saveServerUrl('');
      expect(await readSavedServerUrl(), '');
    });
  });
}
