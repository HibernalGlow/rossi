import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/page/setting/global/sync_setting_page.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../network/server/support/fake_breeze_server.dart';
import '../support/global_setting_test_helper.dart';

/// C/S 模式下 `SyncSettingPage` 只读服务端状态、把动作发给服务端，
/// 不再走客户端侧的 WebDAV / S3 同步实现。
/// `CalmButton` 在加载态会同时挂两份 label，按文字定位会命中多个 Text，
/// 这里统一按「按钮 + 文字」定位。
Finder _button(String label) => find.widgetWithText(CalmButton, label);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBreezeServer server;
  late BreezeServerClient client;

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    AppClientModeStore.debugOverride(mode: AppClientMode.server);
    server = FakeBreezeServer();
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
  });

  Future<void> pumpPage(WidgetTester tester) async {
    resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(child: const MaterialApp(home: SyncSettingPage())),
    );
    await tester.pumpAndSettle();
  }

  group('SyncSettingPage 完整 C/S 模式', () {
    testWidgets('展示服务端同步状态卡片', (tester) async {
      server.syncStatus = <String, dynamic>{
        ...server.syncStatus,
        'lastStatus': 'succeeded',
        'lastSyncedAt': 1700000000000,
        'service': 's3',
        'deviceId': 'device-from-server',
        'syncSettings': true,
      };

      await pumpPage(tester);

      expect(find.text(t.settings.syncServerCardTitle), findsOneWidget);
      expect(find.text('device-from-server'), findsOneWidget);
      expect(find.text('S3'), findsOneWidget);
      expect(find.text(t.settings.syncServerStatusSucceeded), findsOneWidget);
      // 服务端状态由 GET /api/v1/sync/status 拉取。
      expect(server.requests.first.path, '/api/v1/sync/status');
    });

    testWidgets('点「立即同步」把命令发给服务端，而不是本地同步', (tester) async {
      await pumpPage(tester);

      await tester.tap(_button(t.settings.syncNow));
      await tester.pumpAndSettle();

      final runRequest = server.requests.firstWhere(
        (request) => request.path == '/api/v1/sync/run',
      );
      final body = jsonDecode(runRequest.body) as Map<String, dynamic>;
      expect(body['mode'], ServerSyncMode.auto);
      // 客户端的同步开关随请求一起下发，服务端据此决定同步哪些内容。
      expect(body['syncSettings'], isFalse);
      expect(body['syncPlugins'], isFalse);

      // 只碰服务端同步端点，没有走到任何本地 WebDAV / S3 实现。
      expect(
        server.requests.map((request) => request.path),
        everyElement(startsWith('/api/v1/sync/')),
      );
    });

    testWidgets('解密失败弹确认，确认后改用 forceUpload 覆盖云端', (tester) async {
      server.onSyncRun = (_) => httpJsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 409,
          'reason': ServerSyncReason.decryptionFailed,
          'message': 'cloud data cannot be decrypted',
        },
      }, status: 409);

      await pumpPage(tester);

      await tester.tap(_button(t.settings.syncNow));
      await tester.pumpAndSettle();

      // 密钥错误提示 + 强制覆盖确认弹窗。
      expect(find.text(t.settings.syncKeyErrorTitle), findsOneWidget);
      expect(find.text(t.settings.syncKeyOverwriteConfirm), findsOneWidget);

      await tester.tap(_button(t.settings.syncKeyContinueUpload));
      await tester.pumpAndSettle();

      final runRequests = server.requests
          .where((request) => request.path == '/api/v1/sync/run')
          .toList();
      expect(runRequests.length, 2);
      final first = jsonDecode(runRequests.first.body) as Map<String, dynamic>;
      final second = jsonDecode(runRequests.last.body) as Map<String, dynamic>;
      expect(first['mode'], ServerSyncMode.auto);
      expect(second['mode'], ServerSyncMode.forceUpload);
    });

    testWidgets('取消覆盖时不重发请求', (tester) async {
      server.onSyncRun = (_) => httpJsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 409,
          'reason': ServerSyncReason.decryptionFailed,
          'message': 'cloud data cannot be decrypted',
        },
      }, status: 409);

      await pumpPage(tester);

      await tester.tap(_button(t.settings.syncNow));
      await tester.pumpAndSettle();
      await tester.tap(_button(t.common.cancel));
      await tester.pumpAndSettle();

      expect(
        server.requests.where((request) => request.path == '/api/v1/sync/run'),
        hasLength(1),
      );
    });

    testWidgets('服务端未配置同步时按钮不可用并给出提示', (tester) async {
      server.syncStatus = <String, dynamic>{
        ...server.syncStatus,
        'configured': false,
        'autoSync': false,
        'intervalSeconds': 0,
      };

      await pumpPage(tester);

      expect(find.text(t.settings.syncServerNotConfigured), findsOneWidget);

      await tester.tap(_button(t.settings.syncNow));
      await tester.pumpAndSettle();

      expect(
        server.requests.where((request) => request.path == '/api/v1/sync/run'),
        isEmpty,
      );
    });
  });
}
