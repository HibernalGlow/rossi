import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 备份/恢复里章节已读记录的键名契约：
/// SQLite JSON 快照收集器 → codec 反序列化白名单 → 同步载荷导出与合并。
const _key = 'comicReadChapter';
const _legacyKey = 'comicChapterReadMark';
const _syncKey = 'chapterReadMarks';

String _src(String path) => File(path).readAsStringSync();

void main() {
  group('章节标记的表必须被同步全链路登记', () {
    test('快照收集器写出的键 == codec 认的键', () {
      final snapshot = _src('lib/database/database.dart');
      final codec = _src('lib/page/setting/data_backup/backup_codec.dart');

      expect(
        snapshot,
        contains("'$_key': await read("),
        reason: 'SQLite 快照/备份导出没有带上章节已读表',
      );
      expect(
        codec,
        contains("'$_key': ComicReadChapter.fromJson"),
        reason: '恢复前的全量反序列化白名单漏了 $_key',
      );
      expect(
        codec,
        contains("'$_legacyKey': ComicChapterReadMark.fromJson"),
        reason: '兼容旧版备份的 $_legacyKey 反序列化入口不能丢',
      );
    });

    test('同步载荷的键在导出与合并两侧一致', () {
      final sync = _src('lib/network/sync/comic_sync_core.dart');
      expect(sync, contains("'$_syncKey': chapterReadMarks"));
      expect(sync, contains("data['$_syncKey']"));
    });

    test('阳性对照：改一个字母的键扫不出来（这把尺不是恒真）', () {
      final snapshot = _src('lib/database/database.dart');
      expect(snapshot, isNot(contains("'${_key}X': await read(")));
      expect(snapshot, isNot(contains("'comicReadChapters': await read(")));
    });
  });
}
