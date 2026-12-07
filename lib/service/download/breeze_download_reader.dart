import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:zephyr/service/app_identity/data_migration.dart';

final _canonicalSegment = RegExp(r'^f_[0-9]+$');

/// Locate a canonical Breeze page only if the Rossi record points to the
/// expected per-work directory. No directory creation or legacy import here.
Future<String?> resolveBreezeDownloadAsset({
  required String applicationSupport,
  required String? storedBookRoot,
  required List<String> assetSegments,
}) async {
  if (storedBookRoot == null || assetSegments.length != 4) return null;
  // All four segments come from Rossi's canonical encoder, not from a DB path.
  if (assetSegments.any((segment) => !_canonicalSegment.hasMatch(segment))) {
    return null;
  }
  final parts = [legacyAppIdentity, 'files', 'downloads', ...assetSegments];
  final expected = p.joinAll([applicationSupport, ...parts.take(5)]);
  if (storedBookRoot != expected) return null;
  try {
    // Resolve only the system support anchor; every component inside it must
    // physically stay under the expected path (no linked books/pages).
    final physicalSupport = await Directory(applicationSupport)
        .resolveSymbolicLinks();
    final candidate = File(p.joinAll([applicationSupport, ...parts]));
    if (await candidate.resolveSymbolicLinks() !=
        p.joinAll([physicalSupport, ...parts])) {
      return null;
    }
    final stat = await candidate.stat();
    return stat.type == FileSystemEntityType.file && stat.size > 0
        ? candidate.path
        : null;
  } on FileSystemException {
    return null;
  }
}
