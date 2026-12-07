import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/storage_setting_page.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

FreyaStorageSnapshot _snapshot({
  required String status,
  String? projectRoot,
  bool needsUserAction = false,
}) {
  return FreyaStorageSnapshot(
    status: status,
    freyaRoot: '/tmp/qa/.freya',
    projectRoot: projectRoot,
    databaseDir: projectRoot == null ? null : '$projectRoot/database',
    libraryDir: projectRoot == null ? null : '$projectRoot/library',
    downloadsDir: projectRoot == null ? null : '$projectRoot/downloads',
    pluginsDir: projectRoot == null ? null : '$projectRoot/plugins',
    modelsDir: projectRoot == null ? null : '$projectRoot/models',
    sharedModelsDir: '/tmp/qa/.freya/shared/models',
    cacheDir: projectRoot == null ? null : '$projectRoot/cache',
    configDir: projectRoot == null ? null : '$projectRoot/config',
    logsDir: projectRoot == null ? null : '$projectRoot/logs',
    dataLayoutVersion: 1,
    schemaVersion: 5,
    dataVersion: 2,
    mode: projectRoot == null ? null : 'rossi-v1',
    journalStrategy: projectRoot == null ? null : 'wal',
    migratedFrom: null,
    legacyCandidates: const [],
    message: null,
    needsUserAction: needsUserAction,
  );
}

Future<void> _pumpPage(WidgetTester tester) async {
  await tester.pumpWidget(
    BlocProvider<GlobalSettingCubit>.value(
      value: _TestGlobalSettingCubit(),
      child: const MaterialApp(home: StorageSettingPage()),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(resetFreyaPathsForTest);
  tearDown(resetFreyaPathsForTest);

  testWidgets('StorageSettingPage displays active .freya storage card', (tester) async {
    setFreyaSnapshotForTest(
      _snapshot(
        status: 'active',
        projectRoot: '/tmp/qa/.freya/projects/rossi',
      ),
    );
    await _pumpPage(tester);

    final listScrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    final sectionFinder = find.text(t.settings.freyaSection);
    await tester.scrollUntilVisible(
      sectionFinder,
      200,
      scrollable: listScrollable,
    );
    await tester.pump();

    expect(sectionFinder, findsOneWidget);
    expect(find.text(t.settings.freyaStatusActive), findsOneWidget);
    expect(find.text('/tmp/qa/.freya/projects/rossi'), findsOneWidget);
    expect(find.text(t.settings.freyaDetectAndMigrate), findsOneWidget);
  });

  testWidgets('StorageSettingPage displays permission-required state', (tester) async {
    setFreyaSnapshotForTest(
      _snapshot(
        status: 'permission_required',
        projectRoot: null,
        needsUserAction: true,
      ),
    );
    await _pumpPage(tester);

    final listScrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    final statusFinder = find.text(t.settings.freyaStatusPermissionRequired);
    await tester.scrollUntilVisible(
      statusFinder,
      200,
      scrollable: listScrollable,
    );
    await tester.pump();

    expect(find.text(t.settings.freyaSection), findsOneWidget);
    expect(statusFinder, findsOneWidget);
    expect(find.text('/tmp/qa/.freya'), findsOneWidget);
  });
}
