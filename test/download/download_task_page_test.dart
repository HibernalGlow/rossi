import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/view/download_task.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

DownloadTask _task({
  required int id,
  required String comicId,
  required String comicName,
  required String chapterTitle,
  bool downloading = false,
  bool isCompleted = false,
  int completed = 0,
  int total = 0,
  String stateCode = 'running',
  String phaseCode = 'downloadingChapter',
}) {
  return DownloadTask()
    ..comicId = comicId
    ..comicName = comicName
    ..isCompleted = isCompleted
    ..isDownloading = downloading
    ..status = isCompleted ? '下载完成' : 'running'
    ..taskInfo = DownloadTaskJson(
      from: 'plugin-a',
      comicId: comicId,
      comicName: comicName,
      chapterRef: DownloadChapterTaskRef(
        chapterId: 'ch-$id',
        logicalKey: 'ch-$id',
        title: chapterTitle,
        order: id,
      ),
      stateCode: stateCode,
      phaseCode: phaseCode,
      completedImages: completed,
      totalImages: total,
    );
}

Future<void> _flushDbAndUi(WidgetTester tester) async {
  // FakeAsync 与真实 FFI（写库 → db.changes → asyncMap 重查 → setState）需要交替推进。
  for (var i = 0; i < 4; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });
  tearDown(() async {
    await LocaleSettings.useDeviceLocale();
  });

  testWidgets('同一个漫画的下载中与等待章节只渲染一张分组卡片', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 真实 SQLite 走 FFI，必须放在 runAsync 里，否则 fake async 会把它挂住。
    await tester.runAsync(() async {
      await TestDatabaseHelper.setUpTestDatabase();
      await database.downloadTasks.putMany([
        _task(
          id: 1,
          comicId: 'comic-1',
          comicName: '测试漫画',
          chapterTitle: '第 1 话',
          downloading: true,
          completed: 5,
          total: 10,
        ),
        _task(
          id: 2,
          comicId: 'comic-1',
          comicName: '测试漫画',
          chapterTitle: '第 2 话',
        ),
      ]);
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.phone,
          ),
          home: const DownloadTaskPage(),
        ),
      ),
    );
    await tester.pump();
    // bloc 的 watchIncomplete() 首帧要读真实 SQLite：给一段真实时间再 pump。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // 分区里只有一本漫画：一张分组卡片 = 一处「共 2 章」概览。
    expect(find.text('测试漫画'), findsWidgets);
    expect(find.text('共 2 章'), findsOneWidget);
    // 正在下载的组默认展开，能直接看到两章明细。
    expect(find.text('第 1 话'), findsOneWidget);
    expect(find.text('第 2 话'), findsOneWidget);

    // 点组头可收起，再点一次展开：展开状态与数据刷新解耦。
    await tester.tap(find.text('测试漫画').first);
    await tester.pumpAndSettle();
    expect(find.text('第 1 话'), findsNothing);
    expect(find.text('第 2 话'), findsNothing);

    await tester.tap(find.text('测试漫画').first);
    await tester.pumpAndSettle();
    expect(find.text('第 1 话'), findsOneWidget);
    expect(find.text('第 2 话'), findsOneWidget);

    await tester.runAsync(TestDatabaseHelper.tearDownTestDatabase);
  });

  testWidgets('已完成页展示历史记录，支持清空按钮与关闭保留下载历史开关', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late GlobalSettingStore settings;
    await tester.runAsync(() async {
      await TestDatabaseHelper.setUpTestDatabase();
      settings = resetGlobalSettingForTest();
      await database.downloadTasks.putMany([
        _task(
          id: 1,
          comicId: 'comic-done',
          comicName: '已完成漫画',
          chapterTitle: '第 1 话',
          isCompleted: true,
          completed: 10,
          total: 10,
          stateCode: 'completed',
          phaseCode: 'completed',
        ),
      ]);
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.phone,
          ),
          home: const DownloadTaskPage(),
        ),
      ),
    );
    await _flushDbAndUi(tester);

    // 切到「已完成」Tab，看到历史记录与「保留下载历史」开关（默认开启）。
    await tester.tap(find.text(t.download.completed));
    await tester.pumpAndSettle();
    expect(find.text('已完成漫画'), findsOneWidget);
    expect(find.text(t.settings.keepDownloadHistory), findsOneWidget);
    expect(settings.state.keepDownloadHistory, isTrue);

    // 关闭「保留下载历史」开关后，设置变为 false 且自动清空已完成记录。
    await tester.tap(find.byType(CalmSwitch));
    await _flushDbAndUi(tester);

    expect(settings.state.keepDownloadHistory, isFalse);
    expect(
      await tester.runAsync(() => database.downloadTasks.listCompleted()),
      isEmpty,
    );
    expect(find.text('已完成漫画'), findsNothing);
    expect(find.text(t.download.noCompletedTasks), findsOneWidget);
    expect(find.text(t.download.historyDisabledHint), findsOneWidget);

    // 重新开启开关并写入一条已完成记录，验证顶部「清除已完成」按钮弹窗可清空。
    await tester.tap(find.byType(CalmSwitch));
    await tester.runAsync(() async {
      await database.downloadTasks.put(
        _task(
          id: 2,
          comicId: 'comic-done-2',
          comicName: '第二本已完成',
          chapterTitle: '第 1 话',
          isCompleted: true,
          completed: 5,
          total: 5,
          stateCode: 'completed',
          phaseCode: 'completed',
        ),
      );
    });
    await _flushDbAndUi(tester);
    expect(find.text('第二本已完成'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
    await tester.pumpAndSettle();
    expect(find.text(t.download.clearCompletedConfirm), findsOneWidget);

    await tester.tap(find.text(t.common.delete));
    // 手机布局下弹窗是底部抽屉，需先 pumpAndSettle 完成退场动画让 showCalmDialog 返回结果。
    await tester.pumpAndSettle();
    await _flushDbAndUi(tester);

    expect(find.text('第二本已完成'), findsNothing);
    expect(find.text(t.download.noCompletedTasks), findsOneWidget);

    await tester.runAsync(TestDatabaseHelper.tearDownTestDatabase);
  });

  testWidgets('下载队列支持按漫画整组取消与顶部全部取消', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await TestDatabaseHelper.setUpTestDatabase();
      await database.downloadTasks.putMany([
        _task(
          id: 1,
          comicId: 'comic-a',
          comicName: '漫画甲',
          chapterTitle: '第 1 话',
        ),
        _task(
          id: 2,
          comicId: 'comic-a',
          comicName: '漫画甲',
          chapterTitle: '第 2 话',
        ),
        _task(
          id: 3,
          comicId: 'comic-b',
          comicName: '漫画乙',
          chapterTitle: '第 1 话',
        ),
      ]);
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.phone,
          ),
          home: const DownloadTaskPage(),
        ),
      ),
    );
    await _flushDbAndUi(tester);

    expect(find.text('漫画甲'), findsOneWidget);
    expect(find.text('漫画乙'), findsOneWidget);

    // 点第一本漫画组头的「取消该漫画的全部任务」按钮。
    await tester.tap(find.byTooltip(t.download.cancelGroup).first);
    await tester.pumpAndSettle();
    expect(
      find.text(t.download.cancelGroupConfirm(comicName: '漫画甲', count: 2)),
      findsOneWidget,
    );
    await tester.tap(find.text(t.common.ok));
    await tester.pumpAndSettle();
    await _flushDbAndUi(tester);

    expect(find.text('漫画甲'), findsNothing);
    expect(find.text('漫画乙'), findsOneWidget);

    // 点顶栏「取消全部」按钮清空剩余队列。
    await tester.tap(find.byTooltip(t.download.cancelAll));
    await tester.pumpAndSettle();
    expect(find.text(t.download.cancelAllConfirm(count: 1)), findsOneWidget);
    await tester.tap(find.text(t.common.ok));
    await tester.pumpAndSettle();
    await _flushDbAndUi(tester);

    expect(find.text('漫画乙'), findsNothing);
    expect(find.text(t.download.noTasks), findsOneWidget);

    await tester.runAsync(TestDatabaseHelper.tearDownTestDatabase);
  });
}
