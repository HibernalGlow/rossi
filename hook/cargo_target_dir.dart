import 'dart:io';

import 'package:hooks/hooks.dart';
import 'package:path/path.dart' as p;

/// 把 cargo 的 target 目录从「输入哈希工作区内部」重定向到一个稳定目录，
/// 让 native-assets 构建能跨哈希增量复用。
///
/// 为什么要重定向：`native_toolchain_rust` 用 `input.outputDirectory` 拼
/// `--target-dir`，而 `outputDirectory` 的目录名是整个 HookInput 的 checksum，
/// 其中含 `package_root` 绝对路径与全部 config 字段。于是搬一次仓、升一次
/// SDK 就翻一次哈希，hooks_runner 新建整份 cargo 缓存且**永不回收旧目录**
/// （上游 `build_runner.dart` 里 `TODO dartbug.com/50565 Purge old or unused
/// folders` 至今未实现）。本仓实测：一次搬仓 + 一次 config 变更堆出 4 份
/// 2-5G 缓存，共 15.8G。
///
/// 为什么只能走软链：`--target-dir` 重复传会被 cargo 直接拒绝（实测报
/// "the argument '--target-dir' cannot be used multiple times"），而产物路径
/// 又由同一个 `outputDirectory` 回读，所以改传参或设 `CARGO_TARGET_DIR` 都不
/// 成立 —— 只能让这个路径本身指向稳定目录。
///
/// 稳定目录默认 `/Volumes/BOX/rossi-target/native-assets-hook`（用户 2026-12-01
/// 指定：本机 target 一律放 BOX，并**直接复用已有目录**，不另起新树）。本机内置盘
/// 只剩十几 G，BOX 是 macFUSE、可用三百多 G；`rust/target`（终端 cargo）是 BOX 上
/// `rossi-target` 的软链，`gpu_present` 走 `rossi-target/gpu_present`。
///
/// 这是**独立的 target 根**（`native-assets-hook/` 这一层），不是把 hook 产物直接
/// 写进 `rossi-target/{debug,release}`：hook 恒定带 `--target` 三元组、且注入
/// `CARGO_PROFILE_RELEASE_STRIP`，unit 元数据哈希与终端 cargo 不同。落在自己的
/// 子目录里各用各的 `fingerprint/`，两套指纹不会混。
///
/// ⚠️ BOX 是 **macFUSE**：cargo 并行写产物偶发丢 rlib，编译到某个 crate 时才炸
/// `E0463: can't find crate for X`，每次红的 crate 还不一样（历史实测：APFS 上
/// 2m21s 干净编过，FUSE 上 `-j 8` 必红、`-j 1` 6m37s 才过）。症状与「两套指纹混在
/// 一个 target 里」一模一样，别先急着清缓存：确认没混目录，再 `CARGO_BUILD_JOBS=1` 重编。
///
/// 为什么不写 `packageRoot/rust/target/native-assets`：本机的 `rust/target`
/// 是一条软链（指向 BOX），而 `input.outputDirectory` 拼出来的是
/// `.dart_tool/hooks_runner/...` 下的绝对路径，与 `rust/target` 无关 ——
/// 所以这里必须显式给绝对路径，不能靠软链。
///
/// 构建环境可用 `ROSSI_NATIVE_ASSETS_TARGET_DIR` 覆写 —— Windows 上产物要留
/// D 盘时就设它。macOS 上 BOX 未挂载时自动退回 `~/.cache/rossi-target/...`。
/// 返回 cargo 实际会写入的 target 目录绝对路径，供调用方判断是否在 macFUSE 卷上。
Future<String> useSharedCargoTargetDirectory(HookInput input) async {
  final override = Platform.environment['ROSSI_NATIVE_ASSETS_TARGET_DIR'];
  // 直接复用 BOX 上已有的 hook 缓存目录；另起一棵空目录只会把缓存全丢、
  // 下次构建整棵重编。它与终端 cargo 的 `rossi-target/{debug,release}` 是
  // 各自独立的 target 根（见类注释），两套 fingerprint 不会互相污染。
  // BOX 是 macFUSE，真撞上并行丢 rlib 就 CARGO_BUILD_JOBS=1 重编。
  const boxTarget = '/Volumes/BOX/rossi-target/native-assets-hook';
  final home = Platform.environment['HOME'] ?? '';
  final fallback = p.join(
    input.packageRoot.toFilePath(),
    'rust',
    'target',
    'native-assets',
  );
  final inCache = home.isNotEmpty
      ? p.join(home, '.cache', 'rossi-target', 'native-assets-hook')
      : fallback;
  // BOX 没挂载时退回内置盘，别让 target 指向一个不存在的路径导致构建失败。
  final defaultDir =
      Platform.isMacOS && Directory('/Volumes/BOX').existsSync()
      ? boxTarget
      : inCache;
  final stableDir = Directory(
    override != null && override.isNotEmpty ? override : defaultDir,
  );
  final linkPath = p.join(input.outputDirectory.toFilePath(), 'target');
  final link = Link(linkPath);

  if (await link.exists()) {
    // 目标是软链但目录被清掉时（悬空链），必须重建，不能直接认链。
    if (p.equals(link.targetSync(), stableDir.absolute.path) &&
        await stableDir.exists()) {
      return stableDir.absolute.path;
    }
    await link.delete();
  } else if (await Directory(linkPath).exists()) {
    // 已有一份真实目录＝上一次独立构建的缓存，不静默删别人的产物。
    if (!await Directory(linkPath).list().isEmpty) {
      stderr.writeln('[rossi-hook] $linkPath 已是真实目录，保持原行为（不共享、不清理）');
      return linkPath;
    }
    await Directory(linkPath).delete();
  }

  try {
    await stableDir.create(recursive: true);
    await link.create(stableDir.absolute.path);
    return stableDir.absolute.path;
  } on Object catch (error) {
    // Windows 上没有符号链接权限时退回上游原行为：能编，只是不共享缓存。
    stderr.writeln('[rossi-hook] 稳定 target 软链创建失败，退回原行为: $error');
    await Directory(linkPath).create(recursive: true);
    return linkPath;
  }
}

/// 目标目录是否落在 macFUSE 卷上。
///
/// macFUSE 上 cargo 并行写产物会偶发丢 rlib，表现为 `E0463: can't find crate`。
/// 判据直接读 `mount` 输出：路径前缀匹配到某个挂载点、且该挂载选项里有 `macfuse`。
/// 非 macOS 一律 false。
bool isTargetOnFuseVolume(String path) {
  if (!Platform.isMacOS) return false;
  if (!path.startsWith('/Volumes/')) return false;
  final result = Process.runSync('mount', const []);
  if (result.exitCode != 0) return false;
  for (final line in (result.stdout as String).split('\n')) {
    final onIndex = line.indexOf(' on ');
    final parenIndex = line.lastIndexOf(' (');
    if (onIndex < 0 || parenIndex <= onIndex) continue;
    final mountPoint = line.substring(onIndex + 4, parenIndex);
    final options = line.substring(parenIndex + 2);
    if (!options.contains('macfuse')) continue;
    if (path == mountPoint || path.startsWith('$mountPoint/')) return true;
  }
  return false;
}
