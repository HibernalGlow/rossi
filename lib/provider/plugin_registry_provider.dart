import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';

part 'plugin_registry_provider.g.dart';

/// 全局插件状态：runtime 列表 + getInfo 缓存。
///
/// getInfo 由 service 广播（fetch 成功 / 缓存失效），这里只收快照。
/// 各页订阅本状态做热切换，不再各自 fetch + 本地缓存。
class PluginRegistryState {
  const PluginRegistryState({
    this.plugins = const {},
    this.infos = const {},
    this.infoErrors = const {},
  });

  /// service 当前快照，与 [PluginRegistry.build] 的初始值一致。
  factory PluginRegistryState.fromService(PluginRegistryService service) {
    return PluginRegistryState(
      plugins: service.snapshot,
      infos: service.infoSnapshot,
      infoErrors: service.infoErrorSnapshot,
    );
  }

  final Map<String, PluginRuntimeState> plugins;
  final Map<String, Map<String, dynamic>> infos;

  /// 最近一次 getInfo 失败的错误文案（成功即清除）。
  final Map<String, String> infoErrors;

  PluginRegistryState copyWith({
    Map<String, PluginRuntimeState>? plugins,
    Map<String, Map<String, dynamic>>? infos,
    Map<String, String>? infoErrors,
  }) {
    return PluginRegistryState(
      plugins: plugins ?? this.plugins,
      infos: infos ?? this.infos,
      infoErrors: infoErrors ?? this.infoErrors,
    );
  }

  String pluginName(String uuid) {
    final name = infos[uuid]?['name']?.toString().trim() ?? '';
    return name.isNotEmpty ? name : uuid;
  }

  String? pluginIconUrl(String uuid) =>
      infos[uuid]?['iconUrl']?.toString().trim();

  bool hasCapability(String uuid, String flag) => infos[uuid]?[flag] == true;

  List<String> capablePlugins(String flag) {
    return PluginRegistryService.I
        .sortPlugins(
          plugins.values.where(
            (p) => p.isActive && hasCapability(p.uuid, flag),
          ),
        )
        .map((p) => p.uuid)
        .toList();
  }
}

/// 插件注册表服务的注入点：生产环境就是进程级单例，
/// 测试可 `overrideWith` 换成替身。
@Riverpod(keepAlive: true)
PluginRegistryService pluginRegistryService(Ref ref) => PluginRegistryService.I;

/// 全局插件注册表：runtime 列表与 getInfo 快照的唯一在读入口。
@Riverpod(keepAlive: true)
class PluginRegistry extends _$PluginRegistry {
  @override
  PluginRegistryState build() {
    final service = ref.watch(pluginRegistryServiceProvider);
    final subscriptions = <StreamSubscription<Object?>>[];

    void push(PluginRegistryState Function(PluginRegistryState current) next) {
      if (!ref.mounted) return;
      state = next(state);
    }

    subscriptions
      ..add(
        service.stream.listen(
          (plugins) => push((current) => current.copyWith(plugins: plugins)),
        ),
      )
      ..add(
        service.infoStream.listen(
          (infos) => push((current) => current.copyWith(infos: infos)),
        ),
      )
      ..add(
        service.infoErrorStream.listen(
          (errors) => push((current) => current.copyWith(infoErrors: errors)),
        ),
      );

    ref.onDispose(() {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    });

    // info 由 PluginRegistryService.init() 从 DB 水合后经 infoStream 广播；
    // 这里不再触发全量 getInfo（安装/更新/启用路径会主动刷新单个插件）。
    return PluginRegistryState.fromService(service);
  }

  Future<void> refresh() =>
      ref.read(pluginRegistryServiceProvider).refreshFromDb();
}

/// 把 service 的三条广播流合并成全局插件状态流。
///
/// [PluginRegistry] 自己用 `ref` 订阅；`DiscoverCubit` / `PluginHomeCubit`
/// 这些页面局部 Cubit 本轮不迁移，它们在构造期就要跟随全局变化、又拿不到
/// `WidgetRef`，所以保留这个不依赖 Widget 层的入口。
Stream<PluginRegistryState> pluginRegistryStateStream(
  PluginRegistryService service,
) {
  late final StreamController<PluginRegistryState> controller;
  final subscriptions = <StreamSubscription<Object?>>[];
  var current = PluginRegistryState.fromService(service);

  void push(PluginRegistryState Function(PluginRegistryState current) next) {
    if (controller.isClosed) return;
    current = next(current);
    controller.add(current);
  }

  controller = StreamController<PluginRegistryState>(
    onListen: () {
      subscriptions
        ..add(
          service.stream.listen(
            (plugins) => push((state) => state.copyWith(plugins: plugins)),
          ),
        )
        ..add(
          service.infoStream.listen(
            (infos) => push((state) => state.copyWith(infos: infos)),
          ),
        )
        ..add(
          service.infoErrorStream.listen(
            (errors) => push((state) => state.copyWith(infoErrors: errors)),
          ),
        );
    },
    onCancel: () {
      final pending = List<StreamSubscription<Object?>>.of(subscriptions);
      subscriptions.clear();
      for (final subscription in pending) {
        subscription.cancel();
      }
    },
  );
  return controller.stream;
}
