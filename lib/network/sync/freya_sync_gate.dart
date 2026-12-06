import 'package:zephyr/src/rust/api/freya_sync.dart';

/// Returns false without running [body] if the other Rossi entry already holds
/// the shared lock. Legacy storage keeps its current behavior.
Future<bool> runWithFreyaSyncLease(
  String? freyaRossiRoot,
  Future<void> Function(FreyaSyncLease?) body,
) async {
  if (freyaRossiRoot == null) {
    await body(null);
    return true;
  }
  final lease = await tryBeginFreyaSync(root: freyaRossiRoot);
  if (lease == null) return false;
  try {
    await body(lease);
    return true;
  } finally {
    try {
      await lease.finish();
    } finally {
      lease.dispose();
    }
  }
}

/// Manual sync reports contention instead of displaying a false success.
class FreyaSyncBusy implements Exception {
  const FreyaSyncBusy();
}
