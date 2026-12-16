import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/service/download/remote_export.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

/// 构造一个和 breeze-server `services/export.rs` 同构的 ZIP：
/// `metadata.json` + `chapters.json` + `001 - 第一话/001.jpg`。
Uint8List buildServerZip() {
  final archive = Archive();
  void addBytes(String name, List<int> bytes) {
    archive.addFile(ArchiveFile.bytes(name, bytes));
  }

  addBytes('metadata.json', utf8.encode('{"comicId":"c1"}'));
  addBytes('chapters.json', utf8.encode('[]'));
  addBytes('001 - 第一话/001.jpg', Uint8List.fromList(const [1, 2, 3, 4]));
  addBytes('001 - 第一话/002.jpg', Uint8List.fromList(const [5, 6, 7, 8]));
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

BreezeServerClient fakeClient({
  required Uint8List zipBytes,
  String disposition = 'attachment; filename="测试漫画.zip"',
  int status = 200,
  void Function(http.Request request)? onRequest,
}) {
  return BreezeServerClient(
    baseUrl: 'http://127.0.0.1:8080',
    httpClient: MockClient((request) async {
      onRequest?.call(request);
      if (status != 200) {
        return http.Response(
          jsonEncode({
            'error': {'code': status, 'message': 'export failed'},
          }),
          status,
        );
      }
      return http.Response.bytes(
        zipBytes,
        200,
        headers: {
          'content-type': 'application/zip',
          'content-disposition': disposition,
        },
      );
    }),
  );
}

void main() {
  setUpAll(() async {
    // 文件夹导出会调用 Rust 侧的解压实现。
    await initRustLib(silent: true);
  });

  group('exportServerComic ZIP', () {
    test('流式写文件，文件名取自 Content-Disposition', () async {
      final root = await Directory.systemTemp.createTemp('breeze_srv_export_');
      addTearDown(() => root.delete(recursive: true));
      final zipBytes = buildServerZip();
      final client = fakeClient(zipBytes: zipBytes);
      addTearDown(client.close);

      final result = await exportServerComic(
        client: client,
        source: 'breeze',
        comicId: 'c1',
        type: ExportType.zip,
        exportPath: root.path,
      );

      final file = File(result.path);
      expect(await file.exists(), isTrue);
      expect(p.basename(result.path), '测试漫画.zip');
      expect(result.title, '测试漫画');
      expect(await file.readAsBytes(), zipBytes);
      // 临时 `.part` 文件必须被提交清理掉。
      final leftovers = await root
          .list()
          .where((entity) => entity.path.contains('.part'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('同目录重名时追加序号而不是覆盖', () async {
      final root = await Directory.systemTemp.createTemp('breeze_srv_export_');
      addTearDown(() => root.delete(recursive: true));
      final client = fakeClient(zipBytes: buildServerZip());
      addTearDown(client.close);

      final first = await exportServerComic(
        client: client,
        source: 'breeze',
        comicId: 'c1',
        type: ExportType.zip,
        exportPath: root.path,
      );
      final second = await exportServerComic(
        client: client,
        source: 'breeze',
        comicId: 'c1',
        type: ExportType.zip,
        exportPath: root.path,
      );

      expect(first.path, isNot(second.path));
      expect(p.basename(second.path), '测试漫画 (2).zip');
    });

    test('服务端报错时向上抛出，不留下半成品文件', () async {
      final root = await Directory.systemTemp.createTemp('breeze_srv_export_');
      addTearDown(() => root.delete(recursive: true));
      final client = fakeClient(zipBytes: Uint8List(0), status: 404);
      addTearDown(client.close);

      await expectLater(
        exportServerComic(
          client: client,
          source: 'breeze',
          comicId: 'c1',
          type: ExportType.zip,
          exportPath: root.path,
        ),
        throwsA(isA<BreezeServerException>()),
      );
      expect(await root.list().toList(), isEmpty);
    });
  });

  group('exportServerComic 文件夹', () {
    test('下载流式 ZIP 后解压，章节目录落到目标位置', () async {
      final root = await Directory.systemTemp.createTemp('breeze_srv_export_');
      addTearDown(() => root.delete(recursive: true));
      final client = fakeClient(
        zipBytes: buildServerZip(),
        disposition: 'attachment; filename="breeze-comic.zip"',
      );
      addTearDown(client.close);

      final result = await exportServerComic(
        client: client,
        source: 'breeze',
        comicId: 'c1',
        type: ExportType.folder,
        exportPath: root.path,
      );

      expect(Directory(result.path).existsSync(), isTrue);
      expect(result.title, 'breeze-comic');
      final metadata = File(p.join(result.path, 'metadata.json'));
      expect(await metadata.exists(), isTrue);
      expect(await metadata.readAsString(), contains('c1'));
      final chapterImages = Directory(p.join(result.path, '001 - 第一话'))
          .listSync()
          .whereType<File>()
          .toList();
      expect(chapterImages, hasLength(2));
    });
  });

  group('导出辅助函数', () {
    test('fileNameFromContentDisposition 支持三种写法', () {
      expect(
        fileNameFromContentDisposition('attachment; filename="a b.zip"'),
        'a b.zip',
      );
      expect(
        fileNameFromContentDisposition(
          "attachment; filename*=UTF-8''%E6%B5%8B%E8%AF%95.zip",
        ),
        '测试.zip',
      );
      expect(
        fileNameFromContentDisposition('attachment; filename=raw.zip'),
        'raw.zip',
      );
      expect(fileNameFromContentDisposition(null), isNull);
      expect(fileNameFromContentDisposition('attachment'), isNull);
    });

    test('stripArchiveExtension 只去掉 zip / cbz', () {
      expect(stripArchiveExtension('a.zip'), 'a');
      expect(stripArchiveExtension('a.CBZ'), 'a');
      expect(stripArchiveExtension('a.rar'), 'a.rar');
    });

    test('writeStreamToFile 数据为空时不留下文件', () async {
      final root = await Directory.systemTemp.createTemp('breeze_srv_export_');
      addTearDown(() => root.delete(recursive: true));
      final target = p.join(root.path, 'empty.zip');

      await expectLater(
        writeStreamToFile(Stream<List<int>>.empty(), target),
        throwsStateError,
      );
      expect(File(target).existsSync(), isFalse);
      expect(
        root.listSync().where((entity) => entity.path.contains('.part')),
        isEmpty,
      );
    });
  });
}
