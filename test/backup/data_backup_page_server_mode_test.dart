import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/page/setting/data_backup/data_backup_page.dart';
import 'package:zephyr/page/setting/data_backup/server_backup.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../network/server/support/fake_breeze_server.dart';
import '../support/global_setting_test_helper.dart';

/// 内存版文件适配层：不弹文件对话框，也不写真实磁盘。
class _FakeServerBackupFiles extends ServerBackupFiles {
  _FakeServerBackupFiles({this.pick, this.export});

  final PickedServerBackup? pick;
  final ServerBackupExport? export;

  int pickCalls = 0;
  int saveCalls = 0;
  Uint8List? savedBytes;
  String? savedName;

  @override
  Future<PickedServerBackup?> pickBackup() async {
    pickCalls++;
    return pick;
  }

  @override
  Future<ServerBackupExport> saveExport(
    Uint8List bytes,
    String fileName,
  ) async {
    saveCalls++;
    savedBytes = bytes;
    savedName = fileName;
    return export ?? const ServerBackupExport.cancelled();
  }
}

Finder _button(String label) => find.widgetWithText(CalmButton, label);

/// `DataBackupPage` 在完整 C/S 模式下把整库备份交给 `breeze-server`。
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
    ServerBackupFiles.debugOverride = null;
    await ServerSession.instance.disconnect();
    AppClientModeStore.debugReset();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    resetGlobalSettingForTest();
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: DataBackupPage())),
    );
    await tester.pumpAndSettle();
  }

  group('DataBackupPage 完整 C/S 模式', () {
    testWidgets('导出：请求服务端备份并落盘', (tester) async {
      final files = _FakeServerBackupFiles(
        export: const ServerBackupExport.saved('/tmp/Breeze-backup.json'),
      );
      ServerBackupFiles.debugOverride = files;

      await pumpPage(tester);

      // 副标题说明「备份由服务端导出」。
      expect(find.text(t.dataBackup.serverExportHint), findsOneWidget);

      await tester.tap(find.text(t.dataBackup.exportData));
      await tester.pumpAndSettle();

      final exportRequest = server.requests.firstWhere(
        (request) => request.path == '/api/v1/backup/export',
      );
      expect(exportRequest.request.method, 'GET');
      expect(
        exportRequest.request.url.queryParameters['includeDownloads'],
        'true',
      );
      expect(files.saveCalls, 1);
      // 文件名来自服务端 `Content-Disposition`。
      expect(files.savedName, 'Breeze-backup-1700000000000.json');
      expect(files.savedBytes, server.backupBytes);
      expect(
        find.text(t.dataBackup.savedTo(path: '/tmp/Breeze-backup.json')),
        findsOneWidget,
      );
    });

    testWidgets('导出：用户取消时不提示成功', (tester) async {
      ServerBackupFiles.debugOverride = _FakeServerBackupFiles(
        export: const ServerBackupExport.cancelled(),
      );

      await pumpPage(tester);
      await tester.tap(find.text(t.dataBackup.exportData));
      await tester.pumpAndSettle();

      expect(find.text(t.dataBackup.exportSuccess), findsNothing);
      expect(find.text(t.dataBackup.webDownloadStarted), findsNothing);
    });

    testWidgets('导出：服务端失败时提示导出失败', (tester) async {
      server.onBackupExport = (_) => httpJsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 500,
          'message': 'cannot dump database',
        },
      }, status: 500);
      final files = _FakeServerBackupFiles();
      ServerBackupFiles.debugOverride = files;

      await pumpPage(tester);
      await tester.tap(find.text(t.dataBackup.exportData));
      await tester.pumpAndSettle();

      expect(files.saveCalls, 0);
      expect(find.text(t.dataBackup.exportSuccess), findsNothing);
    });

    testWidgets('导入：选中 .json 后确认，上传给服务端恢复', (tester) async {
      final payload = Uint8List.fromList(
        utf8.encode('{"objectbox":{"userSetting":[]}}'),
      );
      ServerBackupFiles.debugOverride = _FakeServerBackupFiles(
        pick: PickedServerBackup(fileName: 'backup.json', bytes: payload),
      );

      await pumpPage(tester);
      expect(find.text(t.dataBackup.serverImportHint), findsOneWidget);

      await tester.tap(find.text(t.dataBackup.importData));
      await tester.pumpAndSettle();

      // 确认弹窗说明会覆盖服务端数据。
      expect(find.text(t.dataBackup.serverImportConfirm), findsOneWidget);
      await tester.tap(_button(t.dataBackup.kContinue));
      await tester.pumpAndSettle();

      final importRequest = server.requests.firstWhere(
        (request) => request.path == '/api/v1/backup/import',
      );
      expect(importRequest.request.method, 'POST');
      expect(
        importRequest.request.url.queryParameters['restoreDownloads'],
        'true',
      );
      expect(server.lastImportedBackup, payload);
      expect(find.text(t.dataBackup.serverImportSuccess), findsOneWidget);
    });

    testWidgets('导入：确认弹窗取消时不上传', (tester) async {
      ServerBackupFiles.debugOverride = _FakeServerBackupFiles(
        pick: PickedServerBackup(
          fileName: 'backup.json',
          bytes: Uint8List.fromList(utf8.encode('{"objectbox":{}}')),
        ),
      );

      await pumpPage(tester);
      await tester.tap(find.text(t.dataBackup.importData));
      await tester.pumpAndSettle();
      await tester.tap(_button(t.common.cancel));
      await tester.pumpAndSettle();

      expect(
        server.requests.where(
          (request) => request.path == '/api/v1/backup/import',
        ),
        isEmpty,
      );
    });

    testWidgets('导入：没选文件时什么都不发', (tester) async {
      final files = _FakeServerBackupFiles(pick: null);
      ServerBackupFiles.debugOverride = files;

      await pumpPage(tester);
      await tester.tap(find.text(t.dataBackup.importData));
      await tester.pumpAndSettle();

      expect(files.pickCalls, 1);
      expect(server.requests, isEmpty);
    });
  });
}
