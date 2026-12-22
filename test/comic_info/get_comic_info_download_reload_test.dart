import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/bloc/get_comic_info_bloc.dart';
import 'package:zephyr/plugin/local_comic_plugin.dart';
import 'package:zephyr/type/enum.dart';

import '../test_helper.dart';

Map<String, dynamic> _detail({
  required String title,
  required String coverPath,
  String id = 'c1',
  List<Map<String, dynamic>> eps = const <Map<String, dynamic>>[],
}) => <String, dynamic>{
  'comicInfo': <String, dynamic>{
    'id': id,
    'title': title,
    'titleMeta': <dynamic>[],
    'creator': <String, dynamic>{
      'id': '',
      'name': '',
      'avatar': <String, dynamic>{'id': '', 'url': '', 'name': ''},
    },
    'description': '',
    'cover': <String, dynamic>{
      'id': 'cover',
      'url': '',
      'name': '',
      'path': coverPath,
      'extern': <String, dynamic>{'path': coverPath},
    },
    'metadata': <dynamic>[],
    'extern': <String, dynamic>{},
  },
  'eps': eps,
  'recommend': <Map<String, dynamic>>[],
  'extern': <String, dynamic>{},
};

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(() async {
    await TestDatabaseHelper.tearDownTestDatabase();
  });
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  test('下载详情重新加载会读到编辑后的 detailJson', () async {
    final record = createTestDownload('test:c1')
      ..comicId = 'c1'
      ..detailJson = jsonEncode(_detail(title: 'Old', coverPath: 'old.jpg'));
    await database.downloads.put(record);

    final bloc = GetComicInfoBloc(StringSelectCubit());
    addTearDown(bloc.close);

    bloc.add(
      const GetComicInfoEvent(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    var state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.allInfo!.comicInfo.title, 'Old');
    expect(state.allInfo!.comicInfo.cover.path, 'old.jpg');
    expect(state.localCollected, isFalse);

    record.detailJson = jsonEncode(_detail(title: 'New', coverPath: 'new.jpg'));
    await database.downloads.put(record);

    bloc.add(
      const GetComicInfoEvent(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.allInfo!.comicInfo.title, 'New');
    expect(state.allInfo!.comicInfo.cover.path, 'new.jpg');
  });

  test('本地收藏状态与详情同一次 success 返回', () async {
    final record = createTestDownload('test:c2')
      ..comicId = 'c2'
      ..detailJson = jsonEncode(_detail(title: 'T', coverPath: 'c2.jpg'));
    await database.downloads.put(record);
    await database.favorites.put(createTestFavorite('test:c2'));

    final bloc = GetComicInfoBloc(StringSelectCubit());
    addTearDown(bloc.close);
    bloc.add(
      const GetComicInfoEvent(
        comicId: 'c2',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    final state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.localCollected, isTrue);
  });

  test('记录 comicId 与查询键不一致时按解析后的 comicId 查收藏', () async {
    final record = createTestDownload('test:lookup-key')
      ..comicId = 'c9'
      ..detailJson = jsonEncode(_detail(title: 'C9', coverPath: 'c9.jpg'));
    await database.downloads.put(record);
    await database.favorites.put(createTestFavorite('test:c9'));

    final bloc = GetComicInfoBloc(StringSelectCubit());
    addTearDown(bloc.close);
    bloc.add(
      const GetComicInfoEvent(
        comicId: 'lookup-key',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    final state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.comicId, 'c9');
    expect(state.localCollected, isTrue);
  });

  test('已读表写入后 bloc 直接跟随数据库刷新已读集合', () async {
    final record = createTestDownload('test:c4')
      ..comicId = 'c4'
      ..detailJson = jsonEncode(
        _detail(
          title: 'Reactive',
          coverPath: 'c4.jpg',
          eps: <Map<String, dynamic>>[
            <String, dynamic>{'id': 'ch1', 'name': '第1话', 'order': 1},
          ],
        ),
      );
    await database.downloads.put(record);

    final bloc = GetComicInfoBloc(StringSelectCubit());
    addTearDown(bloc.close);
    bloc.add(
      const GetComicInfoEvent(
        comicId: 'c4',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    var state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.readChapterIds, isEmpty);

    // 先订阅再写库，避免变更事件在订阅前到达导致用例空等。
    final refreshed = bloc.stream.firstWhere(
      (s) => s.readChapterIds.contains('ch1'),
    );
    final now = DateTime.now().toUtc();
    await database.readChapters.put(
      ComicReadChapter(
        uniqueKey: comicReadChapterUniqueKey('test', 'c4', 'ch1'),
        source: 'test',
        comicId: 'c4',
        chapterId: 'ch1',
        chapterTitle: '第1话',
        chapterOrder: 1,
        readAt: now,
        updatedAt: now,
      ),
    );

    state = await refreshed;
    expect(state.readChapterIds, {'ch1'});
  });

  test('阅读历史摘要与已读章节随详情同一次 success 返回', () async {
    final readAt = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final record = createTestDownload('test:c3')
      ..comicId = 'c3'
      ..detailJson = jsonEncode(
        _detail(
          title: 'History',
          coverPath: 'c3.jpg',
          eps: <Map<String, dynamic>>[
            <String, dynamic>{'id': 'ch1', 'name': '第1话', 'order': 3},
          ],
        ),
      );
    await database.downloads.put(record);
    await database.histories.put(
      createTestHistory('test:c3')
        ..chapterId = 'ch1'
        ..chapterTitle = '第1话'
        ..chapterOrder = 3
        ..pageIndex = 5
        ..lastReadAt = readAt,
    );
    await database.readChapters.put(
      ComicReadChapter(
        uniqueKey: comicReadChapterUniqueKey('test', 'c3', 'ch1'),
        source: 'test',
        comicId: 'c3',
        chapterId: 'ch1',
        chapterTitle: '第1话',
        chapterOrder: 3,
        readAt: readAt,
        updatedAt: readAt,
      ),
    );

    final cubit = StringSelectCubit();
    final bloc = GetComicInfoBloc(cubit);
    addTearDown(bloc.close);
    bloc.add(
      const GetComicInfoEvent(
        comicId: 'c3',
        from: 'test',
        type: ComicEntryType.download,
      ),
    );
    final state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.success,
    );
    expect(state.readChapterIds, contains('ch1'));
    final expectedTime = readAt.toLocal().toString().substring(0, 19);
    expect(cubit.state, '3-第1话 / 4 / $expectedTime');
  });

  test('本地导入漫画从收藏与历史入口读取下载记录', () async {
    const localId = 'local_1';
    final record = createTestDownload('$kLocalComicPluginId:$localId')
      ..source = kLocalComicPluginId
      ..comicId = localId
      ..detailJson = jsonEncode(
        _detail(id: localId, title: 'Local', coverPath: 'local.jpg'),
      );
    await database.downloads.put(record);

    for (final type in <ComicEntryType>[
      ComicEntryType.favorite,
      ComicEntryType.history,
    ]) {
      final bloc = GetComicInfoBloc(StringSelectCubit());
      addTearDown(bloc.close);
      bloc.add(
        GetComicInfoEvent(
          comicId: localId,
          from: kLocalComicPluginId,
          type: type,
        ),
      );
      final state = await bloc.stream.firstWhere(
        (s) => s.status == GetComicInfoStatus.success,
      );
      expect(state.allInfo!.comicInfo.title, 'Local');
      expect(state.comicInfo, isA<UnifiedComicDownload>());
      expect(state.comicId, localId);
    }
  });

  test('本地导入记录缺失时直接失败，不回退幽灵插件', () async {
    final bloc = GetComicInfoBloc(StringSelectCubit());
    addTearDown(bloc.close);
    bloc.add(
      const GetComicInfoEvent(
        comicId: 'local_missing',
        from: kLocalComicPluginId,
        type: ComicEntryType.favorite,
      ),
    );
    final state = await bloc.stream.firstWhere(
      (s) => s.status == GetComicInfoStatus.failure,
    );
    expect(state.result, contains(t.comicEdit.notFound));
  });
}
