import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/permission_center_setting_page.dart';

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  testWidgets('PermissionCenterSettingPage displays statuses and re-requests All Files Access', (
    tester,
  ) async {
    final requested = <String>[];
    var allFilesGranted = false;

    await tester.pumpWidget(
      MaterialApp(
        home: PermissionCenterSettingPage(
          isAndroidOverride: true,
          statusLoader: () async => <String, dynamic>{
            'platform': 'android',
            'freyaRoot': '/storage/emulated/0/.freya',
            'allFilesAccess': allFilesGranted,
            'storage': false,
            'notifications': true,
            'batteryOptimization': false,
            'installPackages': true,
          },
          permissionRequester: (permission) async {
            requested.add(permission);
            if (permission == 'allFilesAccess') {
              allFilesGranted = true;
            }
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('权限中心'), findsOneWidget);
    expect(find.text('所有文件访问权限 (All Files Access)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rossi_permission_btn_allFilesAccess')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('rossi_permission_btn_allFilesAccess')),
    );
    await tester.pumpAndSettle();
    expect(requested, ['allFilesAccess']);

    await tester.tap(find.byKey(const ValueKey('rossi_permission_refresh_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Android 权限状态总览（已授予 3/5）'), findsOneWidget);
  });
}
