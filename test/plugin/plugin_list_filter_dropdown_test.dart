import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/comic_list/cubit/comic_list_cubit.dart';
import 'package:zephyr/page/comic_list/models/comic_list_scene.dart';
import 'package:zephyr/page/comic_list/models/list_filter_bundle.dart';
import 'package:zephyr/page/comic_list/scene_filter/plugin_list_filter_dialog.dart';
import 'package:zephyr/page/comic_list/scene_filter/plugin_list_filter_schema.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  testWidgets(
    '云端收藏筛选从底部滑入，支持拖动关闭和确认排序',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      tester.view.padding = const FakeViewPadding(top: 30, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 30, bottom: 34);
      addTearDown(tester.view.reset);

      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              page = context;
              return const Scaffold();
            },
          ),
        ),
      );
      Future<PluginListFilterResult?> openFilter() =>
          PluginListFilterDialog.show(
            page,
            scheme: PluginListFilterSchema.fromMap({
              'title': '云端收藏筛选',
              'fields': [
                {
                  'key': 'sort',
                  'kind': 'choice',
                  'label': '排序',
                  'options': [
                    {'label': '新到旧', 'value': 'desc'},
                    {'label': '旧到新', 'value': 'asc'},
                  ],
                },
              ],
            }),
            initialSelections: const {'sort': 'desc'},
          );
      final dismissed = openFilter();
      final panel = find.byType(CalmDialogSurface);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final enteringTop = tester.getTopLeft(panel).dy;
      await tester.pumpAndSettle();
      final bounds = tester.getRect(panel);
      expect(enteringTop, inExclusiveRange(bounds.top, 800.0));
      final confirm = find.widgetWithText(CalmButton, '确定');
      expect(bounds.bottom, 800);
      expect(tester.getRect(confirm).bottom, lessThanOrEqualTo(766));
      await tester.tap(find.text('旧到新'));
      await tester.pumpAndSettle();

      // 抓手高 4，距面板顶部 10。从短条正中按下，松手之前面板就应跟手移动。
      final drag = await tester.startGesture(
        bounds.topCenter + const Offset(0, 12),
      );
      await drag.moveBy(const Offset(0, 24));
      await drag.moveBy(Offset(0, bounds.height * 0.65));
      await tester.pump();
      expect(tester.getTopLeft(panel).dy, greaterThan(bounds.top));
      await drag.up();
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(await dismissed, isNull);

      final result = openFilter();
      await tester.pumpAndSettle();
      final originalSort = find.widgetWithText(CalmFilterChip, '新到旧');
      expect(tester.widget<CalmFilterChip>(originalSort).selected, isTrue);
      await tester.tap(find.text('旧到新'));
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final resolved = await result;
      expect(resolved?.selections, {'sort': 'asc'});
      expect(resolved?.jumpPage, isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  test('parses dropdown filter field and resolves defaults', () {
    final schema = PluginListFilterSchema.fromMap({
      'title': '筛选',
      'fields': [
        {
          'key': 'week',
          'kind': 'dropdown',
          'label': '更新时间',
          'options': [
            {
              'label': '第2期',
              'value': 'w2',
              'result': {
                'core': {'week': 'w2'},
              },
            },
            {
              'label': '第1期',
              'value': 'w1',
              'result': {
                'core': {'week': 'w1'},
              },
            },
          ],
        },
        {
          'key': 'type',
          'kind': 'choice',
          'label': '分类',
          'options': [
            {
              'label': '日漫',
              'value': 'manga',
              'result': {
                'core': {'type': 'manga'},
              },
            },
          ],
        },
      ],
    });

    final resolved = schema.resolve(
      requestedSelections: const {'week': 'w2'},
      defaultSelections: const {'week': 'w1', 'type': 'manga'},
    );

    expect(resolved.selections, {'week': 'w2', 'type': 'manga'});
    expect(resolved.core, {'week': 'w2', 'type': 'manga'});
  });

  testWidgets('filter dialog dropdown selects options and renders children', (
    tester,
  ) async {
    final schema = PluginListFilterSchema.fromMap({
      'title': '筛选',
      'fields': [
        {
          'key': 'week',
          'kind': 'dropdown',
          'label': '更新时间',
          'options': [
            for (var i = 0; i < 30; i++)
              {'label': '第${i + 1}期', 'value': 'w${i + 1}', 'result': {}},
          ],
        },
        {
          'key': 'type',
          'kind': 'dropdown',
          'label': '分类',
          'options': [
            {
              'label': '日漫',
              'value': 'manga',
              'result': {},
              'children': [
                {'label': '汉化', 'value': 'manga_cn', 'result': {}},
              ],
            },
          ],
        },
      ],
    });

    PluginListFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await PluginListFilterDialog.show(
                    context,
                    scheme: schema,
                    initialSelections: const {'week': 'w1', 'type': 'manga'},
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('更新时间'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('第1期'), findsOneWidget);

    await tester.tap(find.text('第1期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第2期'));
    await tester.pumpAndSettle();
    expect(find.text('第2期'), findsOneWidget);

    // children 选项以缩进项直接渲染，可直接选中。
    await tester.tap(find.text('日漫'));
    await tester.pumpAndSettle();
    expect(find.textContaining('汉化'), findsOneWidget);
    await tester.tap(find.textContaining('汉化'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(result?.selections, {'week': 'w2', 'type': 'manga_cn'});
    expect(result?.jumpPage, isNull);
  });
  testWidgets('back closes the dropdown before the filter dialog', (
    tester,
  ) async {
    final schema = PluginListFilterSchema.fromMap({
      'title': '筛选',
      'fields': [
        {
          'key': 'week',
          'kind': 'dropdown',
          'label': '更新时间',
          'options': [
            {'label': '第2期', 'value': 'w2', 'result': {}},
            {'label': '第1期', 'value': 'w1', 'result': {}},
          ],
        },
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  PluginListFilterDialog.show(
                    context,
                    scheme: schema,
                    initialSelections: const {'week': 'w1'},
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第1期'));
    await tester.pumpAndSettle();
    expect(find.text('第2期'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('第2期'), findsNothing);
    expect(find.text('确定'), findsOneWidget);
  });

  testWidgets('filter dialog supports fixed page jump input and validation', (
    tester,
  ) async {
    final schema = PluginListFilterSchema.fromMap({
      'title': '筛选',
      'fields': [
        {
          'key': 'sort',
          'kind': 'choice',
          'label': '排序',
          'options': [
            {'label': '最新', 'value': 'dd'},
            {'label': '最热', 'value': 'vd'},
          ],
        },
      ],
    });

    PluginListFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await PluginListFilterDialog.show(
                    context,
                    scheme: schema,
                    initialSelections: const {'sort': 'dd'},
                    currentPage: 3,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('跳转页面'), findsOneWidget);
    expect(find.text('当前第 3 页'), findsOneWidget);

    // 输入 0 校验失败，停留在弹窗内并提示错误。
    final pageField = find.byType(TextField);
    await tester.enterText(pageField, '0');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('请输入大于 0 的页码'), findsOneWidget);
    expect(result, isNull);

    // 非数字会被自动过滤，输入有效页码并修改筛选后一起返回。
    await tester.enterText(pageField, 'a12b');
    await tester.pump();
    expect(find.text('请输入大于 0 的页码'), findsNothing);
    expect(tester.widget<TextField>(pageField).controller?.text, '12');

    await tester.tap(find.text('最热'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(result?.selections, {'sort': 'vd'});
    expect(result?.jumpPage, 12);
  });

  testWidgets('filter dialog renders page jump even without plugin fields', (
    tester,
  ) async {
    PluginListFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await PluginListFilterDialog.show(
                    context,
                    scheme: const PluginListFilterSchema(title: '', fields: []),
                    initialSelections: const {},
                    currentPage: 2,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('当前第 2 页'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(result?.selections, isEmpty);
    expect(result?.jumpPage, 9);
  });

  test('ComicListCubit manages page jump and filter reset semantics', () async {
    final sceneNoFilter = ComicListScene.fromMap({
      'title': '最新更新',
      'body': {
        'request': {'fnPath': 'getLatestData'},
      },
    }, source: 'test-plugin');

    final cubit = ComicListCubit(initialScene: sceneNoFilter);
    addTearDown(cubit.close);

    expect(cubit.state.canOpenFilter, isTrue);
    expect(cubit.state.hasActiveFilter, isFalse);
    expect(cubit.state.startPage, 1);
    expect(cubit.state.currentPage, 1);

    // 滚动翻页只更新 currentPage，不改变 startPage 与 pageJumpNonce。
    cubit.updateCurrentPage(4);
    expect(cubit.state.currentPage, 4);
    expect(cubit.state.startPage, 1);
    expect(cubit.state.pageJumpNonce, 0);
    expect(cubit.state.hasActiveFilter, isFalse);

    // 跳页到第 8 页。
    cubit.applyFilterResult(jumpPage: 8);
    expect(cubit.state.startPage, 8);
    expect(cubit.state.currentPage, 8);
    expect(cubit.state.pageJumpNonce, 1);
    expect(cubit.state.hasActiveFilter, isTrue);

    // 滚动到第 10 页后再跳回第 8 页，pageJumpNonce 必须自增以强制重新加载。
    cubit.updateCurrentPage(10);
    cubit.applyFilterResult(jumpPage: 8);
    expect(cubit.state.startPage, 8);
    expect(cubit.state.currentPage, 8);
    expect(cubit.state.pageJumpNonce, 2);

    // 注入筛选 bundle 后测试筛选变更与跳页组合。
    final bundle = ListFilterBundle(
      scheme: PluginListFilterSchema.fromMap({
        'title': '筛选',
        'fields': [
          {
            'key': 'sort',
            'kind': 'choice',
            'label': '排序',
            'options': [
              {
                'label': '最新',
                'value': 'dd',
                'result': {
                  'core': {'sort': 'dd'},
                },
              },
              {
                'label': '最热',
                'value': 'vd',
                'result': {
                  'core': {'sort': 'vd'},
                },
              },
            ],
          },
        ],
      }),
      defaultSelections: const {'sort': 'dd'},
    );
    cubit.emit(
      cubit.state.copyWith(
        filterBundle: bundle,
        filterSelections: const {'sort': 'dd'},
      ),
    );

    // 筛选未变且未填跳页：保持现状不重载。
    final nonceBeforeNoop = cubit.state.pageJumpNonce;
    cubit.applyFilterResult(selections: const {'sort': 'dd'});
    expect(cubit.state.pageJumpNonce, nonceBeforeNoop);
    expect(cubit.state.startPage, 8);

    // 筛选变化且未填跳页：自动重置回第 1 页。
    cubit.applyFilterResult(selections: const {'sort': 'vd'});
    expect(cubit.state.filterSelections, {'sort': 'vd'});
    expect(cubit.state.startPage, 1);
    expect(cubit.state.currentPage, 1);
    expect(cubit.state.pageJumpNonce, nonceBeforeNoop + 1);

    // 筛选变化同时指定跳页：直接跳到目标页。
    cubit.applyFilterResult(selections: const {'sort': 'dd'}, jumpPage: 6);
    expect(cubit.state.filterSelections, {'sort': 'dd'});
    expect(cubit.state.startPage, 6);
    expect(cubit.state.currentPage, 6);
    expect(cubit.state.pageJumpNonce, nonceBeforeNoop + 2);
  });
}
