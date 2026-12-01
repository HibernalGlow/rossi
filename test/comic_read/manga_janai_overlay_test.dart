import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/setting/real_sr/service/manga_janai_model_config.dart';
import 'package:zephyr/page/setting/real_sr/service/mimage_onnx_model_config.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MangaJaNaiModelConfig', () {
    test('枚举解析回退默认值', () {
      expect(MangaOverlayMode.fromId('off'), MangaOverlayMode.off);
      expect(
        MangaOverlayMode.fromId('monochromeOnly'),
        MangaOverlayMode.monochromeOnly,
      );
      expect(MangaOverlayMode.fromId('allPages'), MangaOverlayMode.allPages);
      expect(MangaOverlayMode.fromId('unknown'), MangaOverlayMode.off);
      expect(MangaOverlayMode.fromId(null), MangaOverlayMode.off);

      expect(MangaScaleMode.fromId('auto'), MangaScaleMode.auto);
      expect(MangaScaleMode.fromId('2x'), MangaScaleMode.x2);
      expect(MangaScaleMode.fromId('4x'), MangaScaleMode.x4);
      expect(MangaScaleMode.fromId('invalid'), MangaScaleMode.auto);
      expect(MangaScaleMode.fromId(null), MangaScaleMode.auto);
    });

    test('clampTolerance 限制在 1..64', () {
      expect(MangaJaNaiModelConfig.clampTolerance(-5), 1);
      expect(MangaJaNaiModelConfig.clampTolerance(0), 1);
      expect(MangaJaNaiModelConfig.clampTolerance(12), 12);
      expect(MangaJaNaiModelConfig.clampTolerance(64), 64);
      expect(MangaJaNaiModelConfig.clampTolerance(999), 64);
    });

    test('selectModelId 按高度档位与 auto 阈值匹配模型', () {
      expect(
        MangaJaNaiModelConfig.selectModelId(900, MangaScaleMode.auto),
        'mangajanai_4x_1200p',
      );
      expect(
        MangaJaNaiModelConfig.selectModelId(1080, MangaScaleMode.auto),
        'mangajanai_2x_1200p',
      );
      expect(
        MangaJaNaiModelConfig.selectModelId(1560, MangaScaleMode.auto),
        'mangajanai_2x_1600p',
      );
      expect(
        MangaJaNaiModelConfig.selectModelId(2100, MangaScaleMode.x4),
        'mangajanai_4x_2048p',
      );
      expect(
        MangaJaNaiModelConfig.selectModelId(800, MangaScaleMode.x2),
        'mangajanai_2x_1200p',
      );

      expect(
        MangaJaNaiModelConfig.expectedScaleForModelId('mangajanai_2x_1600p'),
        2,
      );
      expect(
        MangaJaNaiModelConfig.expectedScaleForModelId('mangajanai_4x_1200p'),
        4,
      );
    });

    test('isPackInstalled 仅在标记、全部 14 个模型和版权文件齐备时为真', () async {
      final tempDir = await Directory.systemTemp.createTemp('mangajanai_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final packDir = MangaJaNaiModelConfig.packDir(tempDir);
      expect(await MangaJaNaiModelConfig.isPackInstalled(packDir), isFalse);

      await packDir.create(recursive: true);
      await File(
        p.join(packDir.path, MangaJaNaiModelConfig.installMarkerFile),
      ).writeAsString('ok');
      expect(await MangaJaNaiModelConfig.isPackInstalled(packDir), isFalse);

      for (final fileName in MangaJaNaiModelConfig.modelFiles.values) {
        await File(
          p.join(packDir.path, fileName),
        ).writeAsBytes(List<int>.filled(2048, 1));
      }
      // 缺少版权文件时仍为 false
      expect(await MangaJaNaiModelConfig.isPackInstalled(packDir), isFalse);

      for (final doc in MangaJaNaiModelConfig.licenseFiles) {
        await File(p.join(packDir.path, doc)).writeAsString('CC BY-NC');
      }
      expect(await MangaJaNaiModelConfig.isPackInstalled(packDir), isTrue);
    });
  });

  group('RealSrSettings MangaJaNai 配置与缓存指纹', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('默认读取与持久化读写及容差夹取', () async {
      expect(
        await RealSrSettings.loadMangaOverlayMode(),
        MangaOverlayMode.off,
      );
      expect(await RealSrSettings.loadMangaScaleMode(), MangaScaleMode.auto);
      expect(
        await RealSrSettings.loadMangaMonoTolerance(),
        MangaJaNaiModelConfig.defaultMonoTolerance,
      );

      await RealSrSettings.saveMangaOverlayMode(
        MangaOverlayMode.monochromeOnly,
      );
      await RealSrSettings.saveMangaScaleMode(MangaScaleMode.x4);
      await RealSrSettings.saveMangaMonoTolerance(120);

      expect(
        await RealSrSettings.loadMangaOverlayMode(),
        MangaOverlayMode.monochromeOnly,
      );
      expect(await RealSrSettings.loadMangaScaleMode(), MangaScaleMode.x4);
      expect(
        await RealSrSettings.loadMangaMonoTolerance(),
        MangaJaNaiModelConfig.maxMonoTolerance,
      );
    });

    test('覆盖层关闭时不改变既有 mimage_onnx cacheKey，开启后纳入指纹', () async {
      await RealSrSettings.saveEngine(SuperResolutionEngine.mimageOnnx);
      await RealSrSettings.saveMImageModel(MImageOnnxModel.realCugan4x);

      await RealSrSettings.saveMangaOverlayMode(MangaOverlayMode.off);
      final offProfile = await RealSrSettings.loadProfile();
      expect(offProfile.cacheKey, 'mimage_onnx_realcugan_4x_0');

      await RealSrSettings.saveMangaOverlayMode(
        MangaOverlayMode.monochromeOnly,
      );
      await RealSrSettings.saveMangaScaleMode(MangaScaleMode.x2);
      await RealSrSettings.saveMangaMonoTolerance(18);
      final onProfile = await RealSrSettings.loadProfile();
      expect(
        onProfile.cacheKey,
        'mimage_onnx_realcugan_4x_0_manga_monochromeOnly_2x_t18',
      );
      expect(await RealSrSettings.loadCacheKey(), onProfile.cacheKey);
    });
  });
}
