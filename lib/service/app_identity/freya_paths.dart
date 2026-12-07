import 'dart:io';

import 'package:path/path.dart' as p;

/// Only the maintenance coordinator may publish this route. No new database
/// may be created to replace a missing or incompatible activated database.
Future<String?>? _resolvedFreyaRoot;

Future<String?> activeFreyaRossiRoot() =>
    _resolvedFreyaRoot ??= _resolveHostFreyaRoot();

Future<String?> _resolveHostFreyaRoot() async {
  final root = freyaHostRoot(Platform.operatingSystem, Platform.environment);
  return root == null ? null : resolveFreyaRossiRoot(root);
}

/// ADR-0019 desktop roots. Without an activation marker callers fall back
/// to their legacy paths, so wiring a platform here changes nothing by itself.
String? freyaHostRoot(String os, Map<String, String> env) {
  switch (os) {
    case 'macos':
      final home = env['HOME'];
      if (home == null || home.isEmpty) return null;
      return p.join(home, 'Library', 'Application Support', 'Freya');
    case 'windows':
      final local = env['LOCALAPPDATA'];
      if (local == null || !p.windows.isAbsolute(local)) return null;
      return p.windows.join(local, 'Freya');
    case 'linux':
      final xdg = env['XDG_DATA_HOME'];
      if (xdg != null && p.posix.isAbsolute(xdg)) return p.posix.join(xdg, 'freya');
      final home = env['HOME'];
      if (home == null || home.isEmpty) return null;
      return p.posix.join(home, '.local', 'share', 'freya');
  }
  return null;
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
