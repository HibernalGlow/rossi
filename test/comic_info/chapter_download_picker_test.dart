import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/cubit/episode_download_status_cubit.dart';
import 'package:zephyr/page/comic_info/widgets/chapter_download_picker.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:venire_design_system/venire_design_system.dart';

DownloadChapter _chapter({
  required String id,
  required int order,
  String? groupTitle,
}) {
  return DownloadChapter(
    id: id,
    displayName: '第 $order 话',
    order: order,
    requestId: id,
    storageId: id,
    groupTitle: groupTitle ?? '',
    extern: const <String, dynamic>{},
    images: const <DownloadImage>[],
  );
}

/// 打开选择器的宿主：把返回值记下来，方便断言「取消 = null」。
class _PickerHost extends StatelessWidget {
  const _PickerHost({
    required this.chapters,
    required this.status,
    required this.result,
  });

  final List<DownloadChapter> chapters;
  final EpisodeDownloadStatusState status;
  final List<List<DownloadChapter>?> result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final picked = await showChapterDownloadPicker(
              context,
              chapters: chapters,
              status: status,
              comicName: '测试漫画',
            );
            result.add(picked);
          },
          child: const Text('open'),
        ),
      ),
    );
  }
}

void main() {
  setUp(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  Future<_PickerHost> openPicker(
    WidgetTester tester, {
    required List<DownloadChapter> chapters,
    required EpisodeDownloadStatusState status,
    Size size = const Size(400, 900),
    CalmLayoutMode layoutMode = CalmLayoutMode.phone,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final host = _PickerHost(
      chapters: chapters,
      status: status,
      result: <List<DownloadChapter>?>[],
    );
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: CalmTheme.build(
          brightness: Brightness.light,
          layoutMode: layoutMode,
        ),
        home: host,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return host;
  }

  testWidgets('已下载章节置灰不可选，全选只选未下载/失败章节', (tester) async {
    final chapters = [
      _chapter(id: 'ch-1', order: 1),
      _chapter(id: 'ch-2', order: 2),
      _chapter(id: 'ch-3', order: 3),
      _chapter(id: 'ch-4', order: 4),
    ];
    final status = EpisodeDownloadStatusState(
      downloadedIds: const <String>{'ch-1'},
      taskSnaps: const <String, ChapterTaskSnap>{
        'ch-2': ChapterTaskSnap(isDownloading: false, isFailed: true),
        'ch-3': ChapterTaskSnap(isDownloading: true, isFailed: false),
      },
    );

    await openPicker(tester, chapters: chapters, status: status);

    // 初始：已下载 1 / 4，选中 0。
    expect(find.text('已下载 1 / 4'), findsOneWidget);
    expect(find.text('已选择 0 章'), findsNWidgets(2));
    expect(find.text('已下载'), findsOneWidget);
    expect(find.text('下载中'), findsOneWidget);
    expect(find.text('失败'), findsOneWidget);

    // 点已下载章节：不可选，计数不变。
    await tester.tap(find.text('第 1 话'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 0 章'), findsNWidgets(2));

    // 点下载中章节：同样不可选。
    await tester.tap(find.text('第 3 话'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 0 章'), findsNWidgets(2));

    // 全选：只选中第 2 话（失败可重试）与第 4 话（未下载）。
    await tester.tap(find.text('全选'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 2 章'), findsNWidgets(2));

    // 再点一次变成取消全选。
    await tester.tap(find.text('取消全选'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 0 章'), findsNWidgets(2));
  });

  testWidgets('逐章勾选与下一步返回选中章节', (tester) async {
    final chapters = [
      _chapter(id: 'ch-1', order: 1),
      _chapter(id: 'ch-2', order: 2),
    ];
    final host = await openPicker(
      tester,
      chapters: chapters,
      status: const EpisodeDownloadStatusState(),
    );

    // 未选任何章节时「下一步」禁用（不会弹回结果）。
    await tester.tap(find.text('下一步 (0)'));
    await tester.pumpAndSettle();
    expect(host.result, isEmpty);

    await tester.tap(find.text('第 1 话'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 1 章'), findsNWidgets(2));

    await tester.tap(find.text('第 2 话'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 2 章'), findsNWidgets(2));

    await tester.tap(find.text('下一步 (2)'));
    await tester.pumpAndSettle();

    expect(host.result.length, 1);
    expect(host.result.single?.map((chapter) => chapter.id).toList(), <String>[
      'ch-1',
      'ch-2',
    ]);
  });

  testWidgets('全部章节已下载时禁用全选并给出提示', (tester) async {
    final chapters = [
      _chapter(id: 'ch-1', order: 1),
      _chapter(id: 'ch-2', order: 2),
    ];
    await openPicker(
      tester,
      chapters: chapters,
      status: const EpisodeDownloadStatusState(
        downloadedIds: <String>{'ch-1', 'ch-2'},
      ),
    );

    expect(find.text('全部章节已下载'), findsOneWidget);
    expect(find.text('全选'), findsNothing);
    expect(find.text('已选择 0 章'), findsNWidgets(2));
  });

  testWidgets('分组显示：多组时渲染组头与组内全选', (tester) async {
    final chapters = [
      _chapter(id: 'a-1', order: 1, groupTitle: '第一卷'),
      _chapter(id: 'a-2', order: 2, groupTitle: '第一卷'),
      _chapter(id: 'b-1', order: 3, groupTitle: '第二卷'),
    ];
    await openPicker(
      tester,
      chapters: chapters,
      status: const EpisodeDownloadStatusState(),
    );

    expect(find.text('第一卷'), findsOneWidget);
    expect(find.text('第二卷'), findsOneWidget);

    // 组内全选：只选中该组的两章，再次点击取消本组选择。
    await tester.tap(find.byTooltip('全选本组').first);
    await tester.pumpAndSettle();
    expect(find.text('已选择 2 章'), findsNWidgets(2));

    await tester.tap(find.byTooltip('取消本组').first);
    await tester.pumpAndSettle();
    expect(find.text('已选择 0 章'), findsNWidgets(2));
  });

  testWidgets('取消返回 null', (tester) async {
    final host = await openPicker(
      tester,
      chapters: [_chapter(id: 'ch-1', order: 1)],
      status: const EpisodeDownloadStatusState(),
    );

    await tester.tap(find.widgetWithText(CalmButton, '取消'));
    await tester.pumpAndSettle();

    expect(host.result.length, 1);
    expect(host.result.single, isNull);
  });

  testWidgets('320px 窄屏单列显示且不溢出', (tester) async {
    await openPicker(
      tester,
      chapters: [
        _chapter(id: 'ch-1', order: 1),
        _chapter(id: 'ch-2', order: 2),
      ],
      status: const EpisodeDownloadStatusState(),
      size: const Size(320, 700),
    );

    final first = tester.getTopLeft(find.text('第 1 话'));
    final second = tester.getTopLeft(find.text('第 2 话'));
    expect(second.dy, greaterThan(first.dy));
    expect(second.dx, first.dx);
  });

  testWidgets('宽屏双列：两个章节并排', (tester) async {
    await openPicker(
      tester,
      chapters: [
        _chapter(id: 'ch-1', order: 1),
        _chapter(id: 'ch-2', order: 2),
      ],
      status: const EpisodeDownloadStatusState(),
      size: const Size(900, 900),
      layoutMode: CalmLayoutMode.desktop,
    );

    final first = tester.getTopLeft(find.text('第 1 话'));
    final second = tester.getTopLeft(find.text('第 2 话'));
    expect(second.dy, first.dy);
    expect(second.dx, greaterThan(first.dx));
  });
}
