import 'dart:io';

import 'package:path/path.dart' as p;

/// Only the maintenance coordinator may publish this route. No new database
/// may be created to replace a missing or incompatible activated database.
Future<String?>? _resolvedFreyaRoot;

Future<String?> activeFreyaRossiRoot() =>
    _resolvedFreyaRoot ??= _resolveHostFreyaRoot();

Future<String?> _resolveHostFreyaRoot() async {
  if (!Platform.isMacOS) return null;
  final home = Platform.environment['HOME'];
  if (home == null || home.isEmpty) return null;
  return resolveFreyaRossiRoot(
    p.join(home, 'Library', 'Application Support', 'Freya'),
  );
}

Future<String?> resolveFreyaRossiRoot(String root) async {
  if (await File(p.join(root, 'metadata', 'maintenance')).exists()) {
    throw FileSystemException('Freya storage is under maintenance', root);
  }
  final marker = File(p.join(root, 'metadata', 'rossi.active'));
  final target = p.join(root, 'data', 'rossi');
  if (!await marker.exists()) {
    if (await Directory(target).exists() &&
        !await File(p.join(root, 'metadata', 'rossi.rolled-back')).exists()) {
      throw FileSystemException('Freya Rossi cutover is incomplete', target);
    }
    return null;
  }
  if ((await marker.readAsString()).trim() != 'rossi-v1' ||
      !await File(p.join(target, 'db', 'breeze_db.sqlite3')).exists()) {
    throw FileSystemException('Invalid Freya Rossi activation', target);
  }
  return target;
}
