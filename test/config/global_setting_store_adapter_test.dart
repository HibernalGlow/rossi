import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/provider/global_setting_provider.dart';

void main() {
  late GlobalSettingStore store;

  setUp(() {
    GlobalSettingStore.resetForTest();
    store = GlobalSettingStore.instance;
  });

  tearDown(() async {
    await store.cubit.close();
    GlobalSettingStore.resetForTest();
  });

  test('Store、Riverpod 与旧 Cubit 适配器双向同步状态', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final observed = <GlobalSettingState>[];
    final subscription = container.listen(
      globalSettingNotifierProvider,
      (previous, next) => observed.add(next),
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    final cubit = store.cubit;
    store.updateServerUrl('http://127.0.0.1:8080');
    expect(cubit.state.serverUrl, 'http://127.0.0.1:8080');
    expect(
      container.read(globalSettingNotifierProvider).serverUrl,
      'http://127.0.0.1:8080',
    );

    cubit.updateDownloadTargetMode(DownloadTargetMode.server);
    expect(store.state.downloadTargetMode, DownloadTargetMode.server);
    expect(cubit.state, store.state);
    expect(container.read(globalSettingNotifierProvider), store.state);
    await cubit.waitForSettingsWrites();

    final synced = store.state.copyWith(serverUrl: 'https://sync.example');
    await store.applySyncedState(synced);
    expect(cubit.state.serverUrl, 'https://sync.example');

    final restored = synced.copyWith(
      downloadTargetMode: DownloadTargetMode.local,
    );
    store.adoptRestoredState(restored);
    expect(cubit.state, restored);
    expect(observed.last, restored);

    await cubit.close();
    store.updateServerUrl('https://after-close.example');
    expect(cubit.state.serverUrl, 'https://sync.example');
  });
}
