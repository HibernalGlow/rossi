/// Web 上的系统信息占位实现。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器没有进程、环境变量与文件系统路径概念，所有值都退化成安全默认值，
/// 保证 `BreezePlatform` 在 `dart2wasm` 下也能编译并调用。
library;

String get operatingSystem => 'web';

String get operatingSystemVersion => '';

Map<String, String> get environment => const <String, String>{};

String get pathSeparator => '/';

int get numberOfProcessors => 1;

String get resolvedExecutable => '';
