import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/setting/data_backup/server_backup.dart';
import 'package:zephyr/util/file/web_file_download.dart';

/// C/S 模式备份的「字节 → 文件」适配层。
///
/// 浏览器下载本身只能在 Web 上跑（`flutter test` 走 VM，命中 stub），这里固定
/// 住两段跨平台约定：非 Web 返回 false 交给文件系统分支、服务端文件名兜底。
void main() {
  group('downloadBytesInBrowser', () {
    test('原生平台返回 false，由调用方走文件系统保存', () {
      final bytes = Uint8List.fromList(<int>[1, 2, 3]);
      expect(downloadBytesInBrowser(bytes, 'Breeze-backup.json'), isFalse);
      expect(
        downloadBytesInBrowser(
          Uint8List(0),
          'empty.json',
          mimeType: 'application/json',
        ),
        isFalse,
      );
    });
  });

  group('serverBackupFileName', () {
    test('沿用服务端给的名字', () {
      expect(
        serverBackupFileName(
          'Breeze-backup-1700000000000.json',
          timestampMs: 1,
        ),
        'Breeze-backup-1700000000000.json',
      );
      expect(
        serverBackupFileName('  backup.JSON ', timestampMs: 1),
        'backup.JSON',
      );
    });

    test('空名字用时间戳兜底，缺扩展名补 .json', () {
      expect(
        serverBackupFileName('', timestampMs: 42),
        'Breeze-backup-42.json',
      );
      expect(
        serverBackupFileName('   ', timestampMs: 42),
        'Breeze-backup-42.json',
      );
      expect(serverBackupFileName('backup', timestampMs: 42), 'backup.json');
    });
  });

  group('ServerBackupFiles', () {
    tearDown(() => ServerBackupFiles.debugOverride = null);

    test('默认实现不受注入影响，debugOverride 可整体替换', () async {
      final real = ServerBackupFiles.instance;
      expect(real, isA<ServerBackupFiles>());

      final fake = _RecordingFiles(
        pick: PickedServerBackup(
          fileName: 'chosen.json',
          bytes: Uint8List.fromList(<int>[9]),
        ),
        export: const ServerBackupExport.saved('/tmp/out.json'),
      );
      ServerBackupFiles.debugOverride = fake;
      expect(identical(ServerBackupFiles.instance, fake), isTrue);

      final picked = await ServerBackupFiles.instance.pickBackup();
      expect(picked?.fileName, 'chosen.json');
      expect(picked?.length, 1);

      final exported = await ServerBackupFiles.instance.saveExport(
        picked!.bytes,
        picked.fileName,
      );
      expect(exported.status, ServerBackupExportStatus.saved);
      expect(exported.path, '/tmp/out.json');
      expect(fake.savedName, 'chosen.json');
    });

    test('导出结果状态区分浏览器下载 / 落盘 / 取消', () {
      expect(
        const ServerBackupExport.browserDownload().status,
        ServerBackupExportStatus.browserDownload,
      );
      expect(const ServerBackupExport.browserDownload().path, isNull);
      expect(
        const ServerBackupExport.saved('/a.json').status,
        ServerBackupExportStatus.saved,
      );
      expect(const ServerBackupExport.saved('/a.json').path, '/a.json');
      expect(
        const ServerBackupExport.cancelled().status,
        ServerBackupExportStatus.cancelled,
      );
    });
  });
}

class _RecordingFiles extends ServerBackupFiles {
  _RecordingFiles({required this.pick, required this.export});

  final PickedServerBackup? pick;
  final ServerBackupExport export;
  String? savedName;

  @override
  Future<PickedServerBackup?> pickBackup() async => pick;

  @override
  Future<ServerBackupExport> saveExport(
    Uint8List bytes,
    String fileName,
  ) async {
    savedName = fileName;
    return export;
  }
}
