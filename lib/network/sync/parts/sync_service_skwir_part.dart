part of '../sync_service.dart';

const _skwirBlockName = 'skwir';

/// Only the leased desktop host has the two native settings directories.
/// Keep this opaque to globalSetting, settingItems and older/mobile clients.
Future<_SettingsBlockPayload?> _skwirBlock(
  FreyaSyncLease? lease, {
  _SettingsBlockPayload? remote,
}) async {
  if (lease == null ||
      kIsWeb ||
      !const {
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      }.contains(defaultTargetPlatform)) {
    return remote;
  }
  final raw = await lease.syncSkwir(
    remote: remote == null ? null : jsonEncode(remote.data),
  );
  if (raw == null) return null;
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return _SettingsBlockPayload(
    name: _skwirBlockName,
    updatedAt: data['updatedAt'] as int,
    data: data,
  );
}
