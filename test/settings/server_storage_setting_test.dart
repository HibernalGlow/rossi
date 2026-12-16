import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/page/setting/cache/cache_setting_page.dart';
import 'package:zephyr/page/setting/global/server_storage_section.dart';
import 'package:zephyr/page/setting/global/storage_setting_page.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/storage/get_path.dart';

import '../network/server/support/fake_breeze_server.dart';
import '../support/global_setting_test_helper.dart';

/// 完整 C/S 模式下存储页 / 缓存页展示服务端占用并提供清理入口。
///
/// 注意：设置页会顺带扫描本地缓存目录（真实 `dart:io`），widget 测试里这类
/// 真实 IO 在假时钟下不会完成，所以统一用定量 `pump` 而不是 `pumpAndSettle`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBreezeServer server;
  late BreezeServerClient client;

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    AppClientModeStore.debugOverride(
      mode: AppClientMode.server,
      serverUrl: 'http://127.0.0.1:8080',
    );
    // 本地缓存目录指向临时目录，避免扫描到 Flutter SDK 的缓存目录。
    debugCacheRootPath = Directory.systemTemp.path;
    server = FakeBreezeServer();
    server.storageStats = <String, dynamic>{
      'cacheBytes': 2097152, // 2.0 MB
      'downloadsBytes': 1048576, // 1.0 MB
      'databaseBytes': 4096, // 4.0 KB
      'totalBytes': 3153920, // 3.0 MB
    };
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
    ServerSession.instance.attach(
      baseUrl: 'http://127.0.0.1:8080',
      client: client,
    );
  });

  tearDown(() async {
    await ServerSession.instance.disconnect();
    AppClientModeStore.debugReset();
    debugCacheRootPath = null;
  });

  /// 定量推进若干帧：服务端请求是纯内存 Future，几帧内就能落到 UI。
  Future<void> settle(WidgetTester tester, {int frames = 6}) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester, Widget page) async {
    resetGlobalSettingForTest();
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: page)));
    await settle(tester);
  }

  group('StorageSettingPage（完整 C/S 模式）', () {
    testWidgets('展示服务端存储区块与四项占用', (tester) async {
      await pump(tester, const StorageSettingPage());

      expect(find.text(t.settings.serverStorage), findsWidgets);
      expect(find.text(t.settings.serverStorageCache), findsOneWidget);
      expect(find.text(t.settings.serverStorageDownloads), findsOneWidget);
      expect(find.text(t.settings.serverStorageDatabase), findsOneWidget);
      expect(find.text(t.settings.serverStorageTotal), findsOneWidget);
      expect(find.text('2.0 MB'), findsOneWidget);
      expect(find.text('1.0 MB'), findsOneWidget);
      expect(find.text('3.0 MB'), findsOneWidget);

      expect(
        server.requests.any((r) => r.path == '/api/v1/storage/stats'),
        isTrue,
      );
    });

    testWidgets('清理服务端缓存：确认后调用 clear-cache 并刷新统计', (tester) async {
      await pump(tester, const StorageSettingPage());

      final clearButton = find.widgetWithText(CalmButton, t.cache.clear);
      await tester.ensureVisible(clearButton);
      await settle(tester);
      await tester.tap(clearButton);
      await settle(tester);

      expect(find.text(t.settings.serverStorageClear), findsWidgets);
      await tester.tap(find.widgetWithText(CalmButton, t.common.ok));
      await settle(tester);

      expect(
        server.requests.any((r) => r.path == '/api/v1/storage/clear-cache'),
        isTrue,
      );
      expect(
        server.requests.where((r) => r.path == '/api/v1/storage/stats').length,
        greaterThanOrEqualTo(2),
      );
    });

    testWidgets('服务端不可用时给出提示而不是崩溃', (tester) async {
      server.failEverything = true;

      await pump(tester, const StorageSettingPage());

      expect(find.textContaining('读取服务端存储失败'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CacheSettingPage（完整 C/S 模式）', () {
    testWidgets('顶部展示服务端缓存，并保留本地缓存管理', (tester) async {
      await pump(tester, const CacheSettingPage());

      // 服务端区块
      expect(find.text(t.settings.serverStorage), findsWidgets);
      expect(find.text(t.settings.serverStorageCache), findsOneWidget);
      expect(find.text('2.0 MB'), findsOneWidget);

      // 本地缓存管理（非 Web 平台）
      expect(find.text(t.cache.currentCache), findsOneWidget);
      expect(find.text(t.cache.manualClear), findsOneWidget);
      expect(find.text(t.cache.cacheLimit), findsOneWidget);
      expect(
        server.requests.any((r) => r.path == '/api/v1/storage/stats'),
        isTrue,
      );
    });

    testWidgets('服务端清理按钮只打服务端端点', (tester) async {
      await pump(tester, const CacheSettingPage());

      // 服务端区块在前，它的清理按钮是页面上第一个「清理」按钮。
      final clearButton = find.widgetWithText(CalmButton, t.cache.clear).first;
      await tester.ensureVisible(clearButton);
      await settle(tester);
      await tester.tap(clearButton);
      await settle(tester);
      await tester.tap(find.widgetWithText(CalmButton, t.common.ok));
      await settle(tester);

      expect(
        server.requests.any((r) => r.path == '/api/v1/storage/clear-cache'),
        isTrue,
      );
    });
  });

  group('ServerStorageSection 独立渲染', () {
    testWidgets('只给缓存字段时不渲染下载 / 数据库', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: const [
                ServerStorageSection(fields: [ServerStorageField.cache]),
              ],
            ),
          ),
        ),
      );
      await settle(tester);

      expect(find.text(t.settings.serverStorageCache), findsOneWidget);
      expect(find.text(t.settings.serverStorageDownloads), findsNothing);
      expect(find.text(t.settings.serverStorageDatabase), findsNothing);
      expect(find.text(t.settings.serverStorageClear), findsOneWidget);
    });
  });
}
