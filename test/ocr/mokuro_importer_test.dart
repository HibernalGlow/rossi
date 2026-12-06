import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/ocr/mokuro_importer.dart';

void main() {
  test('解析标准 .mokuro 并转为 Rossi OcrPageResult', () {
    final json = jsonEncode({
      'version': '0.2.0',
      'title': 'テスト漫画',
      'volume': 'vol1',
      'pages': [
        {
          'img_path': 'vol1/001.jpg',
          'img_width': 1200,
          'img_height': 1800,
          'blocks': [
            {
              'box': [100, 200, 260, 480],
              'vertical': true,
              'font_size': 28,
              'lines': ['おはよう', 'ございます'],
            },
            {
              'box': [300, 100, 400, 150],
              'vertical': false,
              'lines': ['   '],
            },
          ],
        },
      ],
    });

    final book = MokuroBook.parse(json);
    expect(book.title, 'テスト漫画');
    expect(book.pages.length, 1);

    final page = book.pageForImagePath('/tmp/books/001.jpg');
    expect(page, isNotNull);

    final ocr = page!.toOcrPageResult();
    expect(ocr.pageWidth, 1200);
    expect(ocr.pageHeight, 1800);
    expect(ocr.stageEps.detect, 'mokuro');
    expect(ocr.blocks.length, 1);
    expect(ocr.blocks.first.text, 'おはようございます');
    expect(ocr.blocks.first.quad, [100, 200, 260, 200, 260, 480, 100, 480]);
  });

  test('findSidecarMokuro 能自动发现同级 .mokuro 伴随文件', () async {
    final dir = await Directory.systemTemp.createTemp('rossi_mokuro_test_');
    addTearDown(() => dir.delete(recursive: true));
    final bookDir = Directory(p.join(dir.path, 'vol01'));
    await bookDir.create();
    final sidecar = File('${bookDir.path}.mokuro');
    await sidecar.writeAsString('{"pages":[]}');

    final found = await findSidecarMokuro(bookDir.path);
    expect(found?.path, sidecar.path);
  });
}
