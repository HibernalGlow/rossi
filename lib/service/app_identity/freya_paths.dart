import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/src/rust/api/freya_storage.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

const MethodChannel freyaPlatformChannel = MethodChannel(
  'com.hibernalglow.freya/store',
);

/// Snapshot returned by Rust `core/freya_core` (`freya_prepare_rossi_json`).
class FreyaStorageSnapshot {
  const FreyaStorageSnapshot({
    required this.status,
    required this.freyaRoot,
    required this.projectRoot,
    required this.databaseDir,
    required this.libraryDir,
    required this.downloadsDir,
    required this.pluginsDir,
    required this.modelsDir,
    required this.sharedModelsDir,
    this.sharedMetadataDir,
    this.sharedDownloadsDir,
    required this.cacheDir,
    required this.configDir,
    required this.logsDir,
    required this.dataLayoutVersion,
    required this.schemaVersion,
    required this.dataVersion,
    required this.mode,
    required this.journalStrategy,
    required this.migratedFrom,
    required this.legacyCandidates,
    required this.message,
    required this.needsUserAction,
  });

  final String status;
  final String? freyaRoot;
  final String? projectRoot;
  final String? databaseDir;
  final String? libraryDir;
  final String? downloadsDir;
  final String? pluginsDir;
  final String? modelsDir;
  final String? sharedModelsDir;
  final String? sharedMetadataDir;
  final String? sharedDownloadsDir;
  final String? cacheDir;
  final String? configDir;
  final String? logsDir;
  final int dataLayoutVersion;
  final int schemaVersion;
  final int dataVersion;
  final String? mode;
  final String? journalStrategy;
  final String? migratedFrom;
  final List<String> legacyCandidates;
  final String? message;
  final bool needsUserAction;

  bool get isActive =>
      (status == 'active' ||
          status == 'migrated' ||
          status == 'initialized_fresh') &&
      projectRoot != null &&
      databaseDir != null;

  bool get isPermissionRequired => status == 'permission_required';
  bool get isDivergent => status == 'divergent_legacy_sources';
  bool get isUnderMaintenance => status == 'under_maintenance';

  factory FreyaStorageSnapshot.fromJson(Map<String, dynamic> json) {
    final candidatesRaw = json['legacy_candidates'];
    final freyaRoot = json['freya_root'] as String?;
    final sharedDownloadsDir = json['shared_downloads_dir'] as String?;
    final sharedMetadataDir =
        (json['shared_metadata_dir'] as String?) ??
        (freyaRoot != null ? p.join(freyaRoot, 'shared', 'metadata') : null) ??
        (sharedDownloadsDir != null
            ? p.join(p.dirname(sharedDownloadsDir), 'metadata')
            : null);
    return FreyaStorageSnapshot(
      status: json['status'] as String? ?? 'unavailable',
      freyaRoot: freyaRoot,
      projectRoot: json['project_root'] as String?,
      databaseDir: json['database_dir'] as String?,
      libraryDir: json['library_dir'] as String?,
      downloadsDir: json['downloads_dir'] as String?,
      pluginsDir: json['plugins_dir'] as String?,
      modelsDir: json['models_dir'] as String?,
      sharedModelsDir: json['shared_models_dir'] as String?,
      sharedMetadataDir: sharedMetadataDir,
      sharedDownloadsDir: sharedDownloadsDir,
      cacheDir: json['cache_dir'] as String?,
      configDir: json['config_dir'] as String?,
      logsDir: json['logs_dir'] as String?,
      dataLayoutVersion: (json['data_layout_version'] as num?)?.toInt() ?? 1,
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 5,
      dataVersion: (json['data_version'] as num?)?.toInt() ?? 2,
      mode: json['mode'] as String?,
      journalStrategy: json['journal_strategy'] as String?,
      migratedFrom: json['migrated_from'] as String?,
      legacyCandidates: candidatesRaw is List
          ? candidatesRaw.map((e) => '$e').toList()
          : const [],
      message: json['message'] as String?,
      needsUserAction: json['needs_user_action'] as bool? ?? false,
    );
  }
}

typedef FreyaPrepareInvoker = Future<String> Function({
  String? platformOverrideRoot,
  String? appPrivateRoot,
  required bool hasStoragePermission,
  required bool allowFreshInit,
  required bool registerVenire,
});

@visibleForTesting
FreyaPrepareInvoker? freyaPrepareInvokerForTests;

@visibleForTesting
bool freyaSkipRustPrepareInTest = true;

FreyaStorageSnapshot? _cachedSnapshot;
Future<FreyaStorageSnapshot?>? _prepareFuture;
Future<String?>? _resolvedFreyaRoot;

FreyaStorageSnapshot? get currentFreyaRossiSnapshot => _cachedSnapshot;

@visibleForTesting
void resetFreyaPathsForTest() {
  _cachedSnapshot = null;
  _prepareFuture = null;
  _resolvedFreyaRoot = null;
  freyaPrepareInvokerForTests = null;
  freyaSkipRustPrepareInTest = true;
}

@visibleForTesting
void setFreyaSnapshotForTest(FreyaStorageSnapshot? snapshot) {
  _cachedSnapshot = snapshot;
  _resolvedFreyaRoot = null;
}

/// Calls Rust `freya_core` to detect `.freya/manifest.json` + DB version and migrate
/// legacy data into `.freya/projects/rossi/` if needed. Safe & idempotent.
Future<FreyaStorageSnapshot?> prepareFreyaRossiStorage({
  bool registerVenire = false,
  bool forceRefresh = false,
  @visibleForTesting FreyaPrepareInvoker? invoker,
}) {
  if (!forceRefresh && _prepareFuture != null) return _prepareFuture!;
  if (forceRefresh) {
    _prepareFuture = null;
    _resolvedFreyaRoot = null;
  }
  return _prepareFuture ??= _runPrepareFreyaRossiStorage(
    registerVenire: registerVenire,
    invoker: invoker ?? freyaPrepareInvokerForTests,
  );
}

Future<FreyaStorageSnapshot?> _runPrepareFreyaRossiStorage({
  required bool registerVenire,
  FreyaPrepareInvoker? invoker,
}) async {
  String? platformOverrideRoot;
  String? appPrivateRoot;
  var hasStoragePermission = true;

  if (Platform.isAndroid || Platform.isIOS) {
    final ctx = await fetchPlatformFreyaContext();
    if (ctx == null) {
      return null;
    }
    platformOverrideRoot = ctx['freyaRoot'] as String?;
    appPrivateRoot = ctx['appPrivateRoot'] as String?;
    hasStoragePermission = ctx['hasStoragePermission'] as bool? ?? false;
    if (!hasStoragePermission && invoker == null) {
      final snap = FreyaStorageSnapshot(
        status: 'permission_required',
        freyaRoot: platformOverrideRoot,
        projectRoot: null,
        databaseDir: null,
        libraryDir: null,
        downloadsDir: null,
        pluginsDir: null,
        modelsDir: null,
        sharedModelsDir: null,
        cacheDir: null,
        configDir: null,
        logsDir: null,
        dataLayoutVersion: 1,
        schemaVersion: 5,
        dataVersion: 2,
        mode: null,
        journalStrategy: null,
        migratedFrom: null,
        legacyCandidates: const [],
        message: 'All Files Access permission required for .freya shared root',
        needsUserAction: true,
      );
      _cachedSnapshot = snap;
      return snap;
    }
  }

  final inFlutterTest = Platform.environment.containsKey('FLUTTER_TEST');
  final isSmokeQa = Platform.environment['ROSSI_FREYA_QA_PHASE'] != null;
  if (invoker == null &&
      inFlutterTest &&
      !isSmokeQa &&
      freyaSkipRustPrepareInTest) {
    return _cachedSnapshot;
  }

  try {
    final String rawJson;
    if (invoker != null) {
      rawJson = await invoker(
        platformOverrideRoot: platformOverrideRoot,
        appPrivateRoot: appPrivateRoot,
        hasStoragePermission: hasStoragePermission,
        allowFreshInit: true,
        registerVenire: registerVenire,
      );
    } else {
      await initRustLib();
      rawJson = await _invokeRustPrepare(
        platformOverrideRoot: platformOverrideRoot,
        appPrivateRoot: appPrivateRoot,
        hasStoragePermission: hasStoragePermission,
        allowFreshInit: true,
        registerVenire: registerVenire,
      );
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is Map<String, dynamic>) {
      final snap = FreyaStorageSnapshot.fromJson(decoded);
      _cachedSnapshot = snap;
      _resolvedFreyaRoot = null;
      return snap;
    }
  } catch (error, stackTrace) {
    debugPrint('prepareFreyaRossiStorage failed: $error\n$stackTrace');
  }
  return _cachedSnapshot;
}

Future<String> _invokeRustPrepare({
  String? platformOverrideRoot,
  String? appPrivateRoot,
  required bool hasStoragePermission,
  required bool allowFreshInit,
  required bool registerVenire,
}) async {
  return await freyaPrepareRossiBridge(
    platformOverrideRoot: platformOverrideRoot,
    appPrivateRoot: appPrivateRoot,
    hasStoragePermission: hasStoragePermission,
    allowFreshInit: allowFreshInit,
    registerVenire: registerVenire,
  );
}

@visibleForTesting
Future<String> Function({
  String? platformOverrideRoot,
  String? appPrivateRoot,
  required bool hasStoragePermission,
  required bool allowFreshInit,
  required bool registerVenire,
})
freyaPrepareRossiBridge = freyaPrepareRossiJson;

Future<Map<String, dynamic>?> fetchPlatformFreyaContext() async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    return await freyaPlatformChannel
        .invokeMapMethod<String, dynamic>('getPlatformFreyaContext')
        .timeout(const Duration(seconds: 2));
  } on MissingPluginException {
    return null;
  } on TimeoutException {
    return null;
  } on PlatformException {
    return null;
  }
}

Future<bool> requestAndroidAllFilesAccess() async {
  if (!Platform.isAndroid) return true;
  try {
    final launched = await freyaPlatformChannel
        .invokeMethod<bool>('requestManageExternalStorage')
        .timeout(const Duration(seconds: 3));
    return launched ?? false;
  } catch (_) {
    return false;
  }
}

Future<String?> activeFreyaRossiRoot() async {
  final snap = _cachedSnapshot;
  if (snap != null && snap.isActive) return snap.projectRoot;
  return _resolvedFreyaRoot ??= _resolveHostFreyaRoot();
}

Future<String?> activeFreyaRossiConfigRoot() async {
  final snap = _cachedSnapshot;
  if (snap != null && snap.isActive) return snap.configDir;
  final projectRoot = await activeFreyaRossiRoot();
  return projectRoot == null ? null : p.join(projectRoot, 'config');
}

String? activeFreyaRossiConfigRootSync() {
  final snap = _cachedSnapshot;
  if (snap != null && snap.isActive) return snap.configDir;
  final host = freyaHostRoot(Platform.operatingSystem, Platform.environment);
  if (host == null) return null;
  final projectRoot = resolveFreyaRossiRootSync(host);
  return projectRoot == null ? null : p.join(projectRoot, 'config');
}

Future<String?> _resolveHostFreyaRoot() async {
  final root = freyaHostRoot(Platform.operatingSystem, Platform.environment);
  return root == null ? null : resolveFreyaRossiRoot(root);
}

/// ADR-0023 unified `.freya/` roots:
/// - macOS / Linux: `~/.freya`
/// - Windows: `%USERPROFILE%\.freya`
/// - Android: `<externalStorageRoot>/.freya` (default `/storage/emulated/0/.freya`)
/// - iOS: `<AppGroupContainer>/.freya` (requires native override)
String? freyaHostRoot(
  String os,
  Map<String, String> env, {
  String? platformOverrideRoot,
}) {
  if (platformOverrideRoot != null && platformOverrideRoot.trim().isNotEmpty) {
    final trimmed = platformOverrideRoot.trim();
    if (os == 'windows') {
      return p.windows.basename(trimmed) == '.freya'
          ? trimmed
          : p.windows.join(trimmed, '.freya');
    }
    return p.posix.basename(trimmed) == '.freya'
        ? trimmed
        : p.posix.join(trimmed, '.freya');
  }
  switch (os) {
    case 'macos':
    case 'linux':
      final home = env['HOME'];
      if (home == null || home.isEmpty || !p.posix.isAbsolute(home))
        return null;
      return p.posix.join(home, '.freya');
    case 'windows':
      final profile = env['USERPROFILE'];
      if (profile == null || !p.windows.isAbsolute(profile)) return null;
      return p.windows.join(profile, '.freya');
    case 'android':
      return '/storage/emulated/0/.freya';
    case 'ios':
      return null;
  }
  return null;
}

/// Explicit Application Support parent for ADR-0019 Breeze read-only reference
/// (never derived via `dirname` on `.freya`).
String? breezeApplicationSupportRoot(String os, Map<String, String> env) {
  switch (os) {
    case 'macos':
      final home = env['HOME'];
      if (home == null || home.isEmpty || !p.posix.isAbsolute(home))
        return null;
      return p.posix.join(home, 'Library', 'Application Support');
    case 'windows':
      final local = env['LOCALAPPDATA'];
      if (local == null || !p.windows.isAbsolute(local)) return null;
      return local;
    case 'linux':
      final xdg = env['XDG_DATA_HOME'];
      if (xdg != null && p.posix.isAbsolute(xdg)) return xdg;
      final home = env['HOME'];
      if (home == null || home.isEmpty || !p.posix.isAbsolute(home))
        return null;
      return p.posix.join(home, '.local', 'share');
  }
  return null;
}

Future<String?> resolveFreyaRossiRoot(String root) async {
  if (await File(p.join(root, 'system', 'locks', 'maintenance')).exists()) {
    throw FileSystemException('Freya storage is under maintenance', root);
  }
  final manifestFile = File(p.join(root, 'manifest.json'));
  final target = p.join(root, 'projects', 'rossi');
  if (!await manifestFile.exists()) {
    if (await Directory(target).exists()) {
      throw FileSystemException('Freya Rossi cutover is incomplete', target);
    }
    return null;
  }
  return _parseRossiTargetFromManifest(
    await manifestFile.readAsString(),
    target,
    dbExists: await File(p.join(target, 'database', 'breeze_db.sqlite3'))
        .exists(),
  );
}

/// [resolveFreyaRossiRoot] 的同步版本，供宿主 `main()` 在任何
/// `SharedPreferences.getInstance()` 之前判定。异常语义保持一致。
String? resolveFreyaRossiRootSync(String root) {
  if (File(p.join(root, 'system', 'locks', 'maintenance')).existsSync()) {
    throw FileSystemException('Freya storage is under maintenance', root);
  }
  final manifestFile = File(p.join(root, 'manifest.json'));
  final target = p.join(root, 'projects', 'rossi');
  if (!manifestFile.existsSync()) {
    if (Directory(target).existsSync()) {
      throw FileSystemException('Freya Rossi cutover is incomplete', target);
    }
    return null;
  }
  return _parseRossiTargetFromManifest(
    manifestFile.readAsStringSync(),
    target,
    dbExists: File(p.join(target, 'database', 'breeze_db.sqlite3'))
        .existsSync(),
  );
}

String? _parseRossiTargetFromManifest(
  String rawJson,
  String target, {
  required bool dbExists,
}) {
  final decoded = jsonDecode(rawJson);
  if (decoded is! Map<String, dynamic>) {
    throw FileSystemException('Invalid Freya manifest', target);
  }
  if (decoded['product'] != 'Freya') {
    throw FileSystemException('Invalid Freya manifest product', target);
  }
  final layoutVersion = (decoded['data_layout_version'] as num?)?.toInt() ?? 0;
  if (layoutVersion <= 0 || layoutVersion > 1) {
    throw FileSystemException('Unsupported Freya data_layout_version', target);
  }
  final projects = decoded['projects'];
  if (projects is! Map) return null;
  final rossi = projects['rossi'];
  if (rossi is! Map) return null;
  final status = rossi['status'];
  if (status == 'rolled_back') return null;
  if (status != 'active' || !dbExists) {
    throw FileSystemException('Invalid Freya Rossi activation', target);
  }
  return target;
}
