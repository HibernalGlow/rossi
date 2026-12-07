import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/download/breeze_download_reader.dart';

void main() {
  test('accepts only the same work’s canonical nonempty asset', () async {
    final root = await Directory.systemTemp.createTemp('breeze-readonly-test-');
    addTearDown(() => root.delete(recursive: true));
    final book = p.join(
      root.path,
      'com.zephyr.breeze',
      'files',
      'downloads',
      'f_1',
      'f_2',
    );
    final page = File(p.join(book, 'f_3', 'f_4'));
    Future<String?> resolve(
      String? record, [
      List<String> segments = const ['f_1', 'f_2', 'f_3', 'f_4'],
    ]) => resolveBreezeDownloadAsset(
      applicationSupport: root.path,
      storedBookRoot: record,
      assetSegments: segments,
    );
    expect(await resolve(book), isNull);
    await page.create(recursive: true);
    expect(await resolve(book), isNull);
    await page.writeAsString('Breeze');
    expect(await resolve(book), page.path);
    expect(await resolve(null), isNull);
    expect(await resolve(p.join(root.path, 'other')), isNull);
    expect(await resolve(p.join(book, '..', 'f_2')), isNull);
    expect(await resolve(book, ['f_1', 'f_2', '..', 'f_4']), isNull);
  });

  test('rejects a book and a page redirected by symbolic links', () async {
    final root = await Directory.systemTemp.createTemp('breeze-redirect-test-');
    addTearDown(() => root.delete(recursive: true));
    final other = await File(p.join(root.path, 'other', 'f_3', 'f_4'))
        .create(recursive: true);
    await other.writeAsString('not Breeze');
    final book = p.join(
      root.path,
      'com.zephyr.breeze',
      'files',
      'downloads',
      'f_1',
      'f_2',
    );
    await Directory(p.dirname(book)).create(recursive: true);
    final bookLink = await Link(book).create(p.dirname(other.parent.path));
    Future<String?> resolve() => resolveBreezeDownloadAsset(
      applicationSupport: root.path,
      storedBookRoot: book,
      assetSegments: const ['f_1', 'f_2', 'f_3', 'f_4'],
    );
    expect(await resolve(), isNull);
    await bookLink.delete();
    await Directory(p.join(book, 'f_3')).create(recursive: true);
    await Link(p.join(book, 'f_3', 'f_4')).create(other.path);
    expect(await resolve(), isNull);
  }, skip: Platform.isWindows ? 'Symlink creation requires privileges' : false);
}
