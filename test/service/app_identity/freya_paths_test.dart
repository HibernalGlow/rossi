import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';

void main() {
  test('host roots follow ADR-0019', () {
    expect(freyaHostRoot('macos', {'HOME': '/Users/a'}),
        '/Users/a/Library/Application Support/Freya');
    expect(freyaHostRoot('windows', {'LOCALAPPDATA': r'C:\Users\a\AppData\Local'}),
        r'C:\Users\a\AppData\Local\Freya');
    expect(freyaHostRoot('windows', {}), isNull);
    expect(freyaHostRoot('linux', {'HOME': '/home/a', 'XDG_DATA_HOME': '/x'}), '/x/freya');
    expect(freyaHostRoot('linux', {'HOME': '/home/a', 'XDG_DATA_HOME': 'rel'}),
        '/home/a/.local/share/freya');
    expect(freyaHostRoot('linux', {'HOME': '/home/a'}), '/home/a/.local/share/freya');
    expect(freyaHostRoot('android', {'HOME': '/x'}), isNull);
  });

  test(
    'only activated Rossi library is selected, with closed failure modes',
    () async {
      final root = await Directory.systemTemp.createTemp('rossi-freya-test');
      addTearDown(() => root.delete(recursive: true));
      Future<String?> resolve() => resolveFreyaRossiRoot(root.path);
      expect(await resolve(), isNull);
      final maintenance = await File('${root.path}/metadata/maintenance')
          .create(recursive: true);
      await expectLater(resolve(), throwsA(isA<FileSystemException>()));
      await maintenance.delete();
      final db = await File('${root.path}/data/rossi/db/breeze_db.sqlite3')
          .create(recursive: true);
      await expectLater(resolve(), throwsA(isA<FileSystemException>()));
      final active = await File('${root.path}/metadata/rossi.active')
          .writeAsString('rossi-v1\n');
      expect(await resolve(), '${root.path}/data/rossi');
      final disabled = await active.rename(
        '${root.path}/metadata/rossi.rolled-back',
      );
      expect(await resolve(), isNull);
      await disabled.rename(active.path);
      await db.delete();
      await expectLater(resolve(), throwsA(isA<FileSystemException>()));
    },
  );
}
