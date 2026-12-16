import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/setting/real_sr/service/android_ncnn_model_config.dart';
import 'package:zephyr/platform/desktop/window_logic.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/type/enum.dart';

/// 重置单例 + 换上新的 mock 存储，模拟一次「冷启动」。
Future<LocalPreferenceStore> coldStart(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  LocalPreferenceStore.resetForTest();
  return LocalPreferenceStore.ensureLoaded();
}

Future<SharedPreferences> rawPrefs() => SharedPreferences.getInstance();

Future<Map<String, dynamic>> storedJson() async {
  final prefs = await rawPrefs();
  final raw = prefs.getString(localPreferenceStoreKey);
  expect(raw, isNotNull, reason: '统一 JSON 键应已写入');
  return jsonDecode(raw!) as Map<String, dynamic>;
}

Map<String, dynamic> section(Map<String, dynamic> json, String name) =>
    json[name] as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('默认状态', () {
    test('没有存档时各领域分组都使用默认值', () async {
      final cubit = await coldStart(<String, Object>{});
      final state = cubit.state;

      expect(state.bookshelf.gridColumns, 0);
      expect(state.bookshelf.customGridColumns, isNull);
      expect(state.webtoon.limitEnabled, isFalse);
      expect(state.webtoon.speedPercent, 50);
      expect(state.pluginHome.homePluginIdOrNull, isNull);
      expect(state.pluginHome.cloudFavoritePluginIdOrNull, isNull);
      expect(state.realSr.autoUpscale, isFalse);
      expect(state.realSr.resolutionThreshold, RealSrResolutionThreshold.p720);
      expect(state.realSr.concurrencyOrNull, isNull);
      expect(state.realSr.tileSize, 256);
      expect(state.realSr.noiseLevel, RealSrNoiseLevel.conservative);
      expect(state.realSr.coreMlFamilyIdOrNull, isNull);
      expect(state.realSr.coreMlVariantFileNameOrNull, isNull);
      expect(state.realSr.androidNcnnMode, AndroidNcnnModelConfig.defaultMode);
      expect(
        state.realSr.androidNcnnNoise,
        AndroidNcnnModelConfig.defaultNoise,
      );
      expect(state.realSr.desktopNcnnMode, AndroidNcnnModelConfig.defaultMode);
      expect(
        state.realSr.desktopNcnnNoise,
        AndroidNcnnModelConfig.defaultNoise,
      );
      expect(state.realSr.ohosUseCpu, isFalse);
      expect(state.update.snoozeUntilMsOrNull, isNull);
      expect(state.update.changelogSeenVersionOrNull, isNull);
      expect(state.desktopWindow.maximized, isFalse);
      expect(state.desktopWindow.closeBehavior, DesktopCloseBehavior.ask);
      expect(state.font.profilePaths, isEmpty);
      expect(state.sync.settingsBlockMetaJsonOrNull, isNull);
    });

    test('迁移标记置位，且统一 JSON 键已写入', () async {
      await coldStart(<String, Object>{});
      final prefs = await rawPrefs();

      expect(prefs.getBool(localPreferenceMigratedKey), isTrue);
      expect(prefs.getString(localPreferenceStoreKey), isNotNull);
    });
  });

  group('一次性迁移', () {
    test('把所有旧散落键合并进对应的领域分组', () async {
      final cubit = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 4,
        'webtoon_scroll_limit_enabled': true,
        'webtoon_scroll_speed_percent': 30,
        'homePluginId': 'plugin-home',
        'cloudFavoritePluginId': 'plugin-cloud',
        'realsr_auto_upscale': true,
        'realsr_resolution_threshold': 'p1440',
        'realsr_concurrency': 3,
        'realsr_tile_size': 512,
        'realsr_noise_level': 'denoise2x',
        'realsr_coreml_family': 'realcugan',
        'realsr_coreml_variant': 'RealCUGAN_2x_no-denoise_block156.mlpackage',
        'realsr_android_ncnn_mode': 'quality',
        'realsr_android_ncnn_noise': 'noise3',
        'realsr_desktop_ncnn_mode': 'quality',
        'realsr_desktop_ncnn_noise': 'noise1',
        'realsr_ohos_use_cpu': true,
        'update_snooze_until_ms': 1735689600000,
        'changelog_seen_version': 'v1.2.3',
        'desktop_window_maximized': true,
        'desktop_close_behavior': 'hide',
        'font_profile_w400': '/fonts/w400.ttf',
        'font_profile_w700': '/fonts/w700.ttf',
        'sync.settings.block.meta.v3': '{"appearance":{"md5":"abc"}}',
      });

      final state = cubit.state;
      expect(state.bookshelf.gridColumns, 4);
      expect(state.bookshelf.customGridColumns, 4);
      expect(state.webtoon.limitEnabled, isTrue);
      expect(state.webtoon.speedPercent, 30);
      expect(state.pluginHome.homePluginId, 'plugin-home');
      expect(state.pluginHome.cloudFavoritePluginId, 'plugin-cloud');
      expect(state.realSr.autoUpscale, isTrue);
      expect(state.realSr.resolutionThreshold, RealSrResolutionThreshold.p1440);
      expect(state.realSr.concurrency, 3);
      expect(state.realSr.tileSize, 512);
      expect(state.realSr.noiseLevel, RealSrNoiseLevel.denoise2x);
      expect(state.realSr.coreMlFamilyId, 'realcugan');
      expect(
        state.realSr.coreMlVariantFileName,
        'RealCUGAN_2x_no-denoise_block156.mlpackage',
      );
      expect(state.realSr.androidNcnnMode, AndroidNcnnMode.quality);
      expect(state.realSr.androidNcnnNoise, AndroidNcnnNoise.noise3);
      expect(state.realSr.desktopNcnnMode, AndroidNcnnMode.quality);
      expect(state.realSr.desktopNcnnNoise, AndroidNcnnNoise.noise1);
      expect(state.realSr.ohosUseCpu, isTrue);
      expect(state.update.snoozeUntilMs, 1735689600000);
      expect(state.update.changelogSeenVersion, 'v1.2.3');
      expect(state.desktopWindow.maximized, isTrue);
      expect(state.desktopWindow.closeBehavior, DesktopCloseBehavior.hide);
      expect(state.font.profilePaths, {
        400: '/fonts/w400.ttf',
        700: '/fonts/w700.ttf',
      });
      expect(state.sync.settingsBlockMetaJson, '{"appearance":{"md5":"abc"}}');
    });

    test('迁移后清理旧键，未知键原样保留', () async {
      await coldStart(<String, Object>{
        'bookshelf_grid_columns': 3,
        'webtoon_scroll_speed_percent': 60,
        'realsr_tile_size': 128,
        'font_profile_w500': '/fonts/w500.ttf',
        'some_unrelated_key': 'keep-me',
      });

      final prefs = await rawPrefs();
      for (final key in <String>[
        'bookshelf_grid_columns',
        'webtoon_scroll_speed_percent',
        'realsr_tile_size',
        'font_profile_w500',
      ]) {
        expect(prefs.containsKey(key), isFalse, reason: '$key 应已清理');
      }
      expect(prefs.getString('some_unrelated_key'), 'keep-me');
    });

    test('保留必须在 runApp 之前独立读取的键', () async {
      await coldStart(<String, Object>{
        'breeze_app_client_mode': 'server',
        'breeze_server_url': 'http://127.0.0.1:8080',
        'sync.device_id': 'device-uuid',
        'bookshelf_grid_columns': 2,
      });

      final prefs = await rawPrefs();
      expect(prefs.getString('breeze_app_client_mode'), 'server');
      expect(prefs.getString('breeze_server_url'), 'http://127.0.0.1:8080');
      expect(prefs.getString('sync.device_id'), 'device-uuid');
      expect(prefs.containsKey('bookshelf_grid_columns'), isFalse);
    });

    test('旧值类型不符时不迁入也不删除', () async {
      final cubit = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 'not-a-number',
      });

      expect(cubit.state.bookshelf.gridColumns, 0);
      final prefs = await rawPrefs();
      expect(prefs.getString('bookshelf_grid_columns'), 'not-a-number');
    });

    test('旧键里的非法值归一化', () async {
      final cubit = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 9,
        'webtoon_scroll_speed_percent': 999,
        'realsr_concurrency': 0,
        'realsr_tile_size': -1,
        'realsr_noise_level': 'unknown-level',
        'desktop_close_behavior': 'not-a-behavior',
      });

      final state = cubit.state;
      expect(state.bookshelf.gridColumns, 0);
      expect(state.webtoon.speedPercent, 100);
      expect(state.realSr.concurrencyOrNull, isNull);
      expect(state.realSr.tileSize, 256);
      expect(state.realSr.noiseLevel, RealSrNoiseLevel.conservative);
      expect(state.desktopWindow.closeBehavior, DesktopCloseBehavior.ask);
    });

    test('迁移只执行一次：置位标记后新增旧键不再被读取', () async {
      final first = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 3,
      });
      expect(first.state.bookshelf.gridColumns, 3);
      expect((await rawPrefs()).getBool(localPreferenceMigratedKey), isTrue);

      // 模拟旧版本应用或外部写入重新造出旧键：已迁移过就不再回读。
      final prefs = await rawPrefs();
      await prefs.setInt('bookshelf_grid_columns', 5);

      LocalPreferenceStore.resetForTest();
      final second = await LocalPreferenceStore.ensureLoaded();
      expect(second.state.bookshelf.gridColumns, 3);
      expect(prefs.getInt('bookshelf_grid_columns'), 5);
    });

    test('标记丢失但统一键存在时以统一键为底叠加旧键', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceStoreKey: jsonEncode(<String, dynamic>{
          'bookshelf': <String, dynamic>{'gridColumns': 3},
          'webtoon': <String, dynamic>{'speedPercent': 70},
        }),
        'webtoon_scroll_speed_percent': 20,
      });

      // 旧键覆盖同名项，统一键里其它字段保留。
      expect(cubit.state.bookshelf.gridColumns, 3);
      expect(cubit.state.webtoon.speedPercent, 20);
    });
  });

  group('统一 JSON 读写', () {
    test('JSON 按领域分组落盘', () async {
      final cubit = await coldStart(<String, Object>{});
      await cubit.setBookshelfGridColumns(2);
      await cubit.setWebtoonScroll(limitEnabled: true, speedPercent: 40);
      await cubit.setRealSrTileSize(384);
      await cubit.setDesktopCloseBehavior(DesktopCloseBehavior.hide);

      final json = await storedJson();
      expect(section(json, 'bookshelf')['gridColumns'], 2);
      expect(section(json, 'webtoon')['limitEnabled'], isTrue);
      expect(section(json, 'webtoon')['speedPercent'], 40);
      expect(section(json, 'realSr')['tileSize'], 384);
      expect(section(json, 'desktopWindow')['closeBehavior'], 'hide');
      expect(json.containsKey('gridColumns'), isFalse, reason: '不再平铺存储');
    });

    test('迁移/更新后重新冷启动能读回同样的状态', () async {
      final cubit = await coldStart(<String, Object>{});
      await cubit.setBookshelfGridColumns(5);
      await cubit.setWebtoonScroll(limitEnabled: true, speedPercent: 25);
      await cubit.setHomePluginId('home-plugin');
      await cubit.setRealSrTileSize(384);
      await cubit.setRealSrResolutionThreshold(RealSrResolutionThreshold.p1080);
      await cubit.setRealSrCoreMlFamilyId('realcugan');
      await cubit.setUpdateSnoozeUntilMs(1700000000000);
      await cubit.setChangelogSeenVersion('v2.0.0');
      await cubit.setDesktopWindowMaximized(true);
      await cubit.setDesktopCloseBehavior(DesktopCloseBehavior.close);
      await cubit.setFontProfilePath(600, '/fonts/w600.ttf');
      await cubit.setSyncSettingsBlockMetaJson('{"reader":{"md5":"x"}}');
      final expected = cubit.state;

      LocalPreferenceStore.resetForTest();
      final reloaded = await LocalPreferenceStore.ensureLoaded();
      expect(reloaded.state, expected);
    });

    test('持久化内容是单个 JSON 键，不再散落旧键', () async {
      final cubit = await coldStart(<String, Object>{});
      await cubit.setBookshelfGridColumns(2);
      await cubit.setWebtoonScroll(speedPercent: 40);

      final prefs = await rawPrefs();
      for (final key in <String>[
        'bookshelf_grid_columns',
        'webtoon_scroll_speed_percent',
        'webtoon_scroll_limit_enabled',
        'realsr_tile_size',
        'desktop_close_behavior',
      ]) {
        expect(prefs.containsKey(key), isFalse, reason: '$key 不应再被写入');
      }
    });

    test('JSON 解析失败时回退默认值且不崩溃', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: 'not-json{{{',
      });

      expect(cubit.state, const LocalPreferenceState());
    });

    test('JSON 是数组时整份回退默认值', () async {
      final listJson = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: jsonEncode(<dynamic>[]),
      });

      expect(listJson.state, const LocalPreferenceState());
    });

    test('字段类型写坏时该字段回退，其余分组保留', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: jsonEncode(<String, dynamic>{
          'bookshelf': <String, dynamic>{'gridColumns': 'oops'},
          'webtoon': <String, dynamic>{'speedPercent': null},
          'realSr': <String, dynamic>{'resolutionThreshold': 42},
          'font': <String, dynamic>{'profilePaths': 'nope'},
          'sync': 'nope',
          'update': <String, dynamic>{'changelogSeenVersion': 'v9.9.9'},
        }),
      });

      final state = cubit.state;
      expect(state.bookshelf.gridColumns, 0);
      expect(state.webtoon.speedPercent, 50);
      expect(state.realSr.resolutionThreshold, RealSrResolutionThreshold.p720);
      expect(state.font.profilePaths, isEmpty);
      expect(state.sync.settingsBlockMetaJson, '');
      // 其它分组不受影响。
      expect(state.update.changelogSeenVersion, 'v9.9.9');
    });

    test('布尔字段写坏时不崩溃，整份回退默认值', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: jsonEncode(<String, dynamic>{
          'webtoon': <String, dynamic>{'limitEnabled': 'nope'},
          'bookshelf': <String, dynamic>{'gridColumns': 4},
        }),
      });

      expect(cubit.state, const LocalPreferenceState());
    });

    test('分组字段越界时归一化', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: jsonEncode(<String, dynamic>{
          'bookshelf': <String, dynamic>{'gridColumns': 77},
          'webtoon': <String, dynamic>{'speedPercent': 5},
          'realSr': <String, dynamic>{'tileSize': 0, 'concurrency': -3},
        }),
      });

      final state = cubit.state;
      expect(state.bookshelf.gridColumns, 0);
      expect(state.webtoon.speedPercent, 10);
      expect(state.realSr.tileSize, 256);
      expect(state.realSr.concurrencyOrNull, isNull);
    });

    test('只有部分分组时，其余分组使用默认值', () async {
      final cubit = await coldStart(<String, Object>{
        localPreferenceMigratedKey: true,
        localPreferenceStoreKey: jsonEncode(<String, dynamic>{
          'bookshelf': <String, dynamic>{'gridColumns': 3},
        }),
      });

      expect(cubit.state.bookshelf.gridColumns, 3);
      expect(cubit.state.realSr.tileSize, 256);
      expect(cubit.state.desktopWindow.closeBehavior, DesktopCloseBehavior.ask);
      expect(cubit.state.font.profilePaths, isEmpty);
    });
  });

  group('领域更新方法', () {
    test('书架列数只接受 0 或 2-5', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setBookshelfGridColumns(4);
      expect(cubit.state.bookshelf.gridColumns, 4);
      expect(cubit.state.bookshelf.customGridColumns, 4);

      await cubit.setBookshelfGridColumns(1);
      expect(cubit.state.bookshelf.gridColumns, 0);
      expect(cubit.state.bookshelf.customGridColumns, isNull);
    });

    test('条漫滑动限速只改传入字段并归一化百分比', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setWebtoonScroll(limitEnabled: true);
      expect(cubit.state.webtoon.limitEnabled, isTrue);
      expect(cubit.state.webtoon.speedPercent, 50);

      await cubit.setWebtoonScroll(speedPercent: 5);
      expect(cubit.state.webtoon.limitEnabled, isTrue);
      expect(cubit.state.webtoon.speedPercent, 10);
    });

    test('插件记忆可以写入与清空', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setHomePluginId('a');
      await cubit.setCloudFavoritePluginId('b');
      expect(cubit.state.pluginHome.homePluginIdOrNull, 'a');
      expect(cubit.state.pluginHome.cloudFavoritePluginIdOrNull, 'b');

      await cubit.setHomePluginId(null);
      expect(cubit.state.pluginHome.homePluginIdOrNull, isNull);
      expect(cubit.state.pluginHome.cloudFavoritePluginIdOrNull, 'b');
    });

    test('RealSR 各字段的写入口保持类型安全', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setRealSrAutoUpscale(true);
      await cubit.setRealSrNoiseLevel(RealSrNoiseLevel.denoise3x);
      await cubit.setRealSrAndroidNcnnMode(AndroidNcnnMode.quality);
      await cubit.setRealSrAndroidNcnnNoise(AndroidNcnnNoise.noise2);
      await cubit.setRealSrDesktopNcnnMode(AndroidNcnnMode.quality);
      await cubit.setRealSrDesktopNcnnNoise(AndroidNcnnNoise.noise1);
      await cubit.setRealSrOhosUseCpu(true);
      await cubit.setRealSrConcurrency(4);
      await cubit.setRealSrCoreMlVariantFileName('variant.mlmodel');

      final realSr = cubit.state.realSr;
      expect(realSr.autoUpscale, isTrue);
      expect(realSr.noiseLevel, RealSrNoiseLevel.denoise3x);
      expect(realSr.androidNcnnMode, AndroidNcnnMode.quality);
      expect(realSr.androidNcnnNoise, AndroidNcnnNoise.noise2);
      expect(realSr.desktopNcnnMode, AndroidNcnnMode.quality);
      expect(realSr.desktopNcnnNoise, AndroidNcnnNoise.noise1);
      expect(realSr.ohosUseCpu, isTrue);
      expect(realSr.concurrencyOrNull, 4);
      expect(realSr.coreMlVariantFileNameOrNull, 'variant.mlmodel');

      await cubit.setRealSrConcurrency(null);
      expect(cubit.state.realSr.concurrencyOrNull, isNull);
    });

    test('字体字重可以逐个设置与整体清空', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setFontProfilePath(400, '/fonts/w400.ttf');
      await cubit.setFontProfilePath(700, ' /fonts/w700.ttf ');
      expect(cubit.state.font.profilePaths, {
        400: '/fonts/w400.ttf',
        700: '/fonts/w700.ttf',
      });
      expect(cubit.state.font.pathForWeight(400), '/fonts/w400.ttf');
      expect(cubit.state.font.pathForWeight(500), isNull);

      await cubit.setFontProfilePath(400, '');
      expect(cubit.state.font.profilePaths, {700: '/fonts/w700.ttf'});

      await cubit.clearFontProfiles();
      expect(cubit.state.font.profilePaths, isEmpty);
    });

    test('更新日志静默期与已读版本可以清空', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setUpdateSnoozeUntilMs(1700000000000);
      await cubit.setChangelogSeenVersion('v1.0.0');
      expect(cubit.state.update.snoozeUntilMs, 1700000000000);
      expect(cubit.state.update.changelogSeenVersion, 'v1.0.0');

      await cubit.setUpdateSnoozeUntilMs(null);
      await cubit.setChangelogSeenVersion(null);
      expect(cubit.state.update.snoozeUntilMsOrNull, isNull);
      expect(cubit.state.update.changelogSeenVersionOrNull, isNull);
    });

    test('桌面窗口状态与关闭行为写入统一偏好', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setDesktopWindowMaximized(true);
      await cubit.setDesktopCloseBehavior(DesktopCloseBehavior.hide);

      expect(cubit.state.desktopWindow.maximized, isTrue);
      expect(
        cubit.state.desktopWindow.closeBehavior,
        DesktopCloseBehavior.hide,
      );

      final json = await storedJson();
      expect(section(json, 'desktopWindow')['maximized'], isTrue);
      expect(section(json, 'desktopWindow')['closeBehavior'], 'hide');
    });

    test('同步块元数据可以写入与清空', () async {
      final cubit = await coldStart(<String, Object>{});

      await cubit.setSyncSettingsBlockMetaJson('{"appearance":"m"}');
      expect(cubit.state.sync.settingsBlockMetaJson, '{"appearance":"m"}');

      await cubit.setSyncSettingsBlockMetaJson(null);
      expect(cubit.state.sync.settingsBlockMetaJsonOrNull, isNull);
    });

    test('值没变化时不重写存储', () async {
      final cubit = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 3,
      });
      final before = (await rawPrefs()).getString(localPreferenceStoreKey);

      await cubit.setBookshelfGridColumns(3);

      expect(cubit.state.bookshelf.gridColumns, 3);
      expect((await rawPrefs()).getString(localPreferenceStoreKey), before);
    });
  });

  group('单例', () {
    test('ensureLoaded 幂等，并发调用共享同一次读取', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'bookshelf_grid_columns': 4,
      });
      LocalPreferenceStore.resetForTest();

      final results = await Future.wait(<Future<LocalPreferenceStore>>[
        LocalPreferenceStore.ensureLoaded(),
        LocalPreferenceStore.ensureLoaded(),
      ]);

      expect(identical(results[0], results[1]), isTrue);
      expect(identical(results[0], LocalPreferenceStore.instance), isTrue);
      expect(results[0].state.bookshelf.gridColumns, 4);
    });

    test('resetForTest 后重新读取磁盘内容', () async {
      final first = await coldStart(<String, Object>{
        'bookshelf_grid_columns': 5,
      });
      expect(first.state.bookshelf.gridColumns, 5);

      LocalPreferenceStore.resetForTest();
      final second = await LocalPreferenceStore.ensureLoaded();
      expect(identical(first, second), isFalse);
      expect(second.state.bookshelf.gridColumns, 5);
    });
  });

  group('Riverpod Provider', () {
    test('localPreferenceProvider 与 LocalPreferenceStore 双向同步', () async {
      await coldStart(<String, Object>{'bookshelf_grid_columns': 3});

      final container = ProviderContainer.test();
      expect(container.read(localPreferenceProvider).bookshelf.gridColumns, 3);

      // 通过 Riverpod Notifier 更新状态
      await container
          .read(localPreferenceProvider.notifier)
          .setBookshelfGridColumns(4);
      expect(container.read(localPreferenceProvider).bookshelf.gridColumns, 4);
      expect(LocalPreferenceStore.instance.state.bookshelf.gridColumns, 4);

      // 通过无 BuildContext 的服务（Store）更新状态，Provider 同步响应
      await LocalPreferenceStore.instance.setWebtoonScroll(
        limitEnabled: true,
        speedPercent: 30,
      );
      final synced = container.read(localPreferenceProvider);
      expect(synced.webtoon.limitEnabled, isTrue);
      expect(synced.webtoon.speedPercent, 30);
    });
  });
}
