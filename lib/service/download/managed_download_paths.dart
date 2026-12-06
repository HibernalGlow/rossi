import 'dart:io';

import 'package:path/path.dart' as p;

/// Legacy records can point at Breeze, a backup, or an external directory.
/// A stored path alone never authorizes changes there. Check containment and
/// reject links between the managed downloads root and the target.
Future<bool> isManagedDownloadMutation(
  String root,
  String target, {
  required FileSystemEntityType leafType,
}) async {
  if (!p.isAbsolute(root) ||
      !p.isAbsolute(target) ||
      p.split(target).contains('..')) {
    return false;
  }
  root = p.normalize(root);
  target = p.normalize(target);
  if (!p.isWithin(root, target)) return false;
  try {
    if (await FileSystemEntity.type(root, followLinks: false) !=
        FileSystemEntityType.directory) {
      return false;
    }
    // Default layout has files/downloads beneath the active data root. Do not
    // trust a files directory redirected to a different application's storage.
    if (await FileSystemEntity.type(p.dirname(root), followLinks: false) !=
        FileSystemEntityType.directory) {
      return false;
    }
    var current = root;
    final segments = p.split(p.relative(target, from: root));
    for (var i = 0; i < segments.length; i++) {
      current = p.join(current, segments[i]);
      final type = await FileSystemEntity.type(current, followLinks: false);
      final expected = i == segments.length - 1
          ? leafType
          : FileSystemEntityType.directory;
      if (type != FileSystemEntityType.notFound && type != expected) {
        return false;
      }
    }
    return true;
  } on FileSystemException {
    return false;
  }
}
