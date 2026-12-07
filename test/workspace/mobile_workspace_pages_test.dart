import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/workspace/mobile/reader_info_sheet.dart';
import 'package:zephyr/workspace/mobile/workspace_mobile_card_page.dart';
import 'package:zephyr/workspace/mobile/workspace_mobile_home_page.dart';
import 'package:zephyr/workspace/mobile/workspace_mobile_insights_page.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/registry/workspace_ids.dart';
import 'package:zephyr/workspace/widgets/collapsible_card.dart';

import '../test_helper.dart';

/// 移动端工作台（Breeze Desk 2.0）组成与交互测试：
/// 首页 Bento 架构、阅读数据 8 卡页、单卡全屏宿主（含全视口约束校验）
/// 以及阅读器居中悬浮三页签工作台。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  setUp(() async {
    await TestDatabaseHelper.cleanComicFolderBoxes();
  });

  Widget host(Widget child) => BlocProvider<GlobalSettingCubit>(
    create: (_) => GlobalSettingCubit(),
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );

  Finder card(String id) =>
      find.byWidgetPredicate((w) => w is CollapsibleCard && w.cardId == id);

  testWidgets('首页：无历史时 hero 走空态，Bento 四面板与工具快捷舱齐全', (tester) async {
    await tester.pumpWidget(host(const WorkspaceMobileHomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(t.workspace.workspaceHome), findsOneWidget);
    expect(find.text(t.workspace.noReadingYet), findsOneWidget);
    expect(find.text(t.workspace.readingInsights), findsOneWidget);
    expect(find.text(t.workspace.readingHistory), findsOneWidget);
    expect(find.text(t.workspace.fileManagement), findsOneWidget);
    // 4 面板快达 Bento 磁贴
    expect(find.text(t.workspace.localComics), findsOneWidget);
    expect(find.text(t.workspace.bookmarks), findsOneWidget);
    expect(find.text(t.workspace.downloadsOffline), findsOneWidget);
    expect(find.text(t.workspace.sourceExtensions), findsOneWidget);
    // 轻量阅读工具舱（替代旧版首页套娃设置卡）
    expect(find.byKey(const ValueKey('mobile_tool_pod_sr')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('mobile_tool_pod_tuning')),
      findsOneWidget,
    );
  });

  testWidgets('首页：有历史时 hero 露出书名与继续入口，点工具舱弹出悬浮配置卡', (tester) async {
    await database.histories.put(createTestHistory('widget-home-1'));
    await tester.pumpWidget(host(const WorkspaceMobileHomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Test Comic widget-home-1'), findsWidgets);
    expect(find.textContaining(t.workspace.continueReading), findsOneWidget);

    // 滚动到工具舱并点击「画面调节」弹出居中悬浮配置卡
    final tuningPod = find.byKey(const ValueKey('mobile_tool_pod_tuning'));
    await tester.ensureVisible(tuningPod);
    await tester.tap(tuningPod);
    await tester.pumpAndSettle();

    expect(find.text(t.workspace.imageTuning), findsWidgets);
  });

  testWidgets('阅读数据页：洞察面板的 8 张卡全部上屏', (tester) async {
    await tester.pumpWidget(host(const WorkspaceMobileInsightsPage()));

    const board = WorkspaceBoardLayout();
    final cards = WorkspaceCardRegistry.I.cardsForPanel(
      WorkspacePanelId.insights,
      board,
    );
    expect(cards.length, 8);
    for (final def in cards) {
      expect(
        card(def.id),
        findsOneWidget,
        reason: '洞察卡 ${def.id} 应当在移动数据页上',
      );
    }
  });

  testWidgets('单卡宿主：reading_streak 与 history 全屏复用无高度约束异常', (tester) async {
    await tester.pumpWidget(
      host(
        const WorkspaceMobileCardPage(
          cardId: WorkspaceCardRegistry.readingStreak,
        ),
      ),
    );
    expect(card(WorkspaceCardRegistry.readingStreak), findsOneWidget);

    // history 为自带 Expanded 滚动体的全视口 standalone 卡片，确认无无界高度崩溃
    await tester.pumpWidget(
      host(
        const WorkspaceMobileCardPage(
          cardId: WorkspaceCardRegistry.history,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.workspace.readingHistory), findsOneWidget);
  });

  testWidgets('Reader 居中悬浮工作台：信息五卡齐全且可切换至画质控制页签', (tester) async {
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showReaderInfoBottomSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    const board = WorkspaceBoardLayout();
    final cards = WorkspaceCardRegistry.I.cardsForPanel(
      WorkspacePanelId.info,
      board,
    );
    expect(cards.length, 5);
    final scrollable = find.byType(Scrollable).first;
    for (final def in cards) {
      await tester.scrollUntilVisible(card(def.id), 160, scrollable: scrollable);
      expect(
        card(def.id),
        findsOneWidget,
        reason: '信息卡 ${def.id} 应当在 Reader 悬浮工作台信息页签里',
      );
    }

    // 切换至「阅读工具 / 画质控制」页签，复用超分与画面调节两张卡
    await tester.tap(find.text(t.workspace.readingTools));
    await tester.pumpAndSettle();
    expect(card(WorkspaceCardRegistry.superResolution), findsOneWidget);
    expect(card(WorkspaceCardRegistry.imageTuning), findsOneWidget);
  });
}
