import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/page/setting/real_sr/service/android_ncnn_model_config.dart';
import 'package:zephyr/util/coreml/coreml_model_config.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

bool get _isDesktop =>
    BreezePlatform.isWindows ||
    BreezePlatform.isLinux ||
    BreezePlatform.isMacOS;

/// RealSR / Real-CUGAN 超分设置
///
/// 这些配置不进入 ObjectBox 的 [GlobalSettingState]，也不进 SQLite：
/// 它们是「本机能力开关」，真正的存储在 [LocalPreferenceStore]，
/// 这里只做类型转换与平台相关的默认值 / 上限处理。
class RealSrSettings {
  RealSrSettings._();

  /// 根据当前运行平台返回推荐的默认并发数。
  ///
  /// - 桌面端（Windows / Linux / macOS）：2
  /// - 移动设备（Android / iOS）：1
  static int get defaultConcurrency {
    if (BreezePlatform.isWindows ||
        BreezePlatform.isLinux ||
        BreezePlatform.isMacOS) {
      return 2;
    }
    if (BreezePlatform.isAndroid || BreezePlatform.isIOS) return 1;
    return 1;
  }

  static Future<LocalPreferenceState> _state() async =>
      (await LocalPreferenceStore.ensureLoaded()).state;

  static Future<bool> loadAutoUpscale() async =>
      (await _state()).realSr.autoUpscale;

  static Future<void> saveAutoUpscale(bool value) =>
      LocalPreferenceStore.instance.setRealSrAutoUpscale(value);

  static Future<RealSrResolutionThreshold> loadResolutionThreshold() async {
    final value = (await _state()).realSr.resolutionThreshold;

    // 桌面端最高 2160p，移动设备最高 1080p
    const desktopMax = RealSrResolutionThreshold.p2160;
    const mobileMax = RealSrResolutionThreshold.p1080;
    final max = _isDesktop ? desktopMax : mobileMax;
    if (value.maxWidth > max.maxWidth) {
      return max;
    }

    return value;
  }

  static Future<void> saveResolutionThreshold(
    RealSrResolutionThreshold value,
  ) => LocalPreferenceStore.instance.setRealSrResolutionThreshold(value);

  static Future<int> loadConcurrency() async =>
      (await _state()).realSr.concurrencyOrNull ?? defaultConcurrency;

  static Future<void> saveConcurrency(int value) =>
      LocalPreferenceStore.instance.setRealSrConcurrency(value);

  static Future<int> loadTileSize() async => (await _state()).realSr.tileSize;

  static Future<void> saveTileSize(int value) =>
      LocalPreferenceStore.instance.setRealSrTileSize(value);

  static Future<RealSrNoiseLevel> loadNoiseLevel() async =>
      (await _state()).realSr.noiseLevel;

  static Future<void> saveNoiseLevel(RealSrNoiseLevel value) =>
      LocalPreferenceStore.instance.setRealSrNoiseLevel(value);

  /// iOS / macOS 使用的 CoreML 模型族，默认 waifu2x（速度优先）。
  static Future<CoreMLModelFamily> loadCoreMLFamily() async {
    final id = (await _state()).realSr.coreMlFamilyId;
    return CoreMLModelConfig.familyById(id) ?? CoreMLModelConfig.defaultFamily;
  }

  static Future<void> saveCoreMLFamily(CoreMLModelFamily value) =>
      LocalPreferenceStore.instance.setRealSrCoreMlFamilyId(value.id);

  /// iOS / macOS 使用的 CoreML 模型变体。
  ///
  /// 如果保存的变体不在当前族中，自动回退到该族第一个变体。
  static Future<CoreMLModelVariant> loadCoreMLVariant(
    CoreMLModelFamily family,
  ) async {
    final fileName = (await _state()).realSr.coreMlVariantFileName;
    return CoreMLModelConfig.variantByFileName(family, fileName) ??
        family.variants.first;
  }

  static Future<void> saveCoreMLVariant(CoreMLModelVariant value) =>
      LocalPreferenceStore.instance.setRealSrCoreMlVariantFileName(
        value.fileName,
      );

  /// Android 使用的 NCNN 超分模式，默认效率优先（waifu2x）。
  static Future<AndroidNcnnMode> loadAndroidNcnnMode() async =>
      (await _state()).realSr.androidNcnnMode;

  static Future<void> saveAndroidNcnnMode(AndroidNcnnMode value) =>
      LocalPreferenceStore.instance.setRealSrAndroidNcnnMode(value);

  /// Android 使用的 NCNN 降噪档位，默认无降噪（适合漫画）。
  static Future<AndroidNcnnNoise> loadAndroidNcnnNoise() async =>
      (await _state()).realSr.androidNcnnNoise;

  static Future<void> saveAndroidNcnnNoise(AndroidNcnnNoise value) =>
      LocalPreferenceStore.instance.setRealSrAndroidNcnnNoise(value);

  /// 桌面端（Windows / Linux）使用的 NCNN 超分模式。
  static Future<AndroidNcnnMode> loadDesktopNcnnMode() async =>
      (await _state()).realSr.desktopNcnnMode;

  static Future<void> saveDesktopNcnnMode(AndroidNcnnMode value) =>
      LocalPreferenceStore.instance.setRealSrDesktopNcnnMode(value);

  /// 桌面端（Windows / Linux）使用的 NCNN 降噪档位。
  static Future<AndroidNcnnNoise> loadDesktopNcnnNoise() async =>
      (await _state()).realSr.desktopNcnnNoise;

  static Future<void> saveDesktopNcnnNoise(AndroidNcnnNoise value) =>
      LocalPreferenceStore.instance.setRealSrDesktopNcnnNoise(value);

  /// OHOS 是否使用 CPU 超分（默认 false，优先使用 Vulkan GPU）。
  static Future<bool> loadOhosUseCpu() async =>
      (await _state()).realSr.ohosUseCpu;

  static Future<void> saveOhosUseCpu(bool value) =>
      LocalPreferenceStore.instance.setRealSrOhosUseCpu(value);
}
