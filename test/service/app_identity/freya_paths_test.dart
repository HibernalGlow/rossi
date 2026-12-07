import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';

void main() {
  setUp(resetFreyaPathsForTest);
  tearDown(resetFreyaPathsForTest);

  test('host roots and Breeze support roots follow ADR-0023', () {
    expect(freyaHostRoot('macos', {'HOME': '/Users/a'}), '/Users/a/.freya');
    expect(freyaHostRoot('linux', {'HOME': '/home/a'}), '/home/a/.freya');
    expect(
      freyaHostRoot('windows', {'USERPROFILE': r'C:\Users\a'}),
      r'C:\Users\a\.freya',
    );
    expect(freyaHostRoot('windows', {}), isNull);
    expect(freyaHostRoot('windows', {'USERPROFILE': 'relative'}), isNull);
    expect(
      freyaHostRoot('android', {'HOME': '/x'}),
      '/storage/emulated/0/.freya',
    );
    expect(
      freyaHostRoot(
        'android',
        {},
        platformOverrideRoot: '/sdcard/Download',
      ),
      '/sdcard/Download/.freya',
    );
    expect(freyaHostRoot('ios', {}), isNull);
    expect(
      freyaHostRoot('ios', {}, platformOverrideRoot: '/var/mobile/AppGroup'),
      '/var/mobile/AppGroup/.freya',
    );

    expect(
      breezeApplicationSupportRoot('macos', {'HOME': '/Users/a'}),
      '/Users/a/Library/Application Support',
    );
    expect(
      breezeApplicationSupportRoot('windows', {'LOCALAPPDATA': r'C:\Local'}),
      r'C:\Local',
    );
    expect(
      breezeApplicationSupportRoot('linux', {
        'HOME': '/home/a',
        'XDG_DATA_HOME': '/xdg',
      }),
      '/xdg',
    );
    expect(
      breezeApplicationSupportRoot('linux', {'HOME': '/home/a'}),
      '/home/a/.local/share',
    );
  });

  test('resolves active Rossi project from manifest.json with fail-closed guards', () async {
    final root = await Directory.systemTemp.createTemp('rossi-freya-test');
    addTearDown(() => root.delete(recursive: true));

    Future<String?> resolveAsync() => resolveFreyaRossiRoot(root.path);
    String? resolveSync() => resolveFreyaRossiRootSync(root.path);

    expect(await resolveAsync(), isNull);
    expect(resolveSync(), isNull);

    // Maintenance lock rejects both sync & async resolution.
    final maintenance = await File(
      '${root.path}/system/locks/maintenance',
    ).create(recursive: true);
    await expectLater(resolveAsync(), throwsA(isA<FileSystemException>()));
    expect(resolveSync, throwsA(isA<FileSystemException>()));
    await maintenance.delete();

    // Project dir without manifest.json indicates incomplete cutover.
    final db = await File(
      '${root.path}/projects/rossi/database/breeze_db.sqlite3',
    ).create(recursive: true);
    await expectLater(resolveAsync(), throwsA(isA<FileSystemException>()));
    expect(resolveSync, throwsA(isA<FileSystemException>()));

    final manifest = File('${root.path}/manifest.json');
    await manifest.writeAsString(
      jsonEncode({
        'product': 'Freya',
        'data_layout_version': 1,
        'projects': {
          'rossi': {
            'schema_version': 5,
            'data_version': 2,
            'status': 'active',
            'mode': 'rossi-v1',
          },
        },
      }),
    );
    expect(await resolveAsync(), '${root.path}/projects/rossi');
    expect(resolveSync(), '${root.path}/projects/rossi');

    // Rolled back deactivates routing without removing data.
    await manifest.writeAsString(
      jsonEncode({
        'product': 'Freya',
        'data_layout_version': 1,
        'projects': {
          'rossi': {
            'schema_version': 5,
            'data_version': 2,
            'status': 'rolled_back',
            'mode': 'rossi-v1',
          },
        },
      }),
    );
    expect(await resolveAsync(), isNull);
    expect(resolveSync(), isNull);

    // Active manifest with missing DB fails closed.
    await manifest.writeAsString(
      jsonEncode({
        'product': 'Freya',
        'data_layout_version': 1,
        'projects': {
          'rossi': {
            'schema_version': 5,
            'data_version': 2,
            'status': 'active',
            'mode': 'rossi-v1',
          },
        },
      }),
    );
    await db.delete();
    await expectLater(resolveAsync(), throwsA(isA<FileSystemException>()));
    expect(resolveSync, throwsA(isA<FileSystemException>()));
  });

  test('prepareFreyaRossiStorage parses Rust snapshot and caches state', () async {
    var calls = 0;
    final snap = await prepareFreyaRossiStorage(
      registerVenire: true,
      forceRefresh: true,
      invoker: ({
        platformOverrideRoot,
        appPrivateRoot,
        required hasStoragePermission,
        required allowFreshInit,
        required registerVenire,
      }) async {
        calls++;
        expect(registerVenire, isTrue);
        expect(allowFreshInit, isTrue);
        return jsonEncode({
          'status': 'migrated',
          'freya_root': '/tmp/freya/.freya',
          'project_root': '/tmp/freya/.freya/projects/rossi',
          'database_dir': '/tmp/freya/.freya/projects/rossi/database',
          'library_dir': '/tmp/freya/.freya/projects/rossi/library',
          'downloads_dir': '/tmp/freya/.freya/projects/rossi/downloads',
          'plugins_dir': '/tmp/freya/.freya/projects/rossi/plugins',
          'models_dir': '/tmp/freya/.freya/projects/rossi/models',
          'shared_models_dir': '/tmp/freya/.freya/shared/models',
          'cache_dir': '/tmp/freya/.freya/projects/rossi/cache',
          'config_dir': '/tmp/freya/.freya/projects/rossi/config',
          'logs_dir': '/tmp/freya/.freya/projects/rossi/logs',
          'data_layout_version': 1,
          'schema_version': 5,
          'data_version': 2,
          'mode': 'rossi-v1',
          'journal_strategy': 'wal',
          'migrated_from': '/Users/a/Library/Application Support/com.hibernalglow.rossi',
          'legacy_candidates': <String>[],
          'needs_user_action': false,
        });
      },
    );

    expect(calls, 1);
    expect(snap, isNotNull);
    expect(snap!.isActive, isTrue);
    expect(snap.status, 'migrated');
    expect(snap.dataLayoutVersion, 1);
    expect(snap.schemaVersion, 5);
    expect(snap.dataVersion, 2);
    expect(currentFreyaRossiSnapshot, same(snap));

    // Non-forced call reuses the cached future without re-invoking Rust.
    final again = await prepareFreyaRossiStorage();
    expect(calls, 1);
    expect(again, same(snap));
  });
}
