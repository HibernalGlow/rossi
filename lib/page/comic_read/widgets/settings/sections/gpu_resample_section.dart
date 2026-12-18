import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/gpu/gpu_present_bridge.dart';
import 'package:zephyr/gpu/gpu_resample_config.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';
import 'package:zephyr/widgets/expressive/expressive_blob.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 阅读器「画面」设置页中的 GPU 缩放与灰阶渲染配置分区。
///
/// 通过 [GpuResampleConfigStore] 持久化并实时驱动 macOS Metal 零拷贝 / wgpu 管线，
/// 无需重开漫画即可在当前页立即生效。
class GpuResampleSection extends StatefulWidget {
  const GpuResampleSection({super.key});

  @override
  State<GpuResampleSection> createState() => _GpuResampleSectionState();
}

class _GpuResampleSectionState extends State<GpuResampleSection> {
  @override
  void initState() {
    super.initState();
    unawaited(GpuResampleConfigStore.instance.ensureLoaded());
  }

  @override
  Widget build(BuildContext context) {
    final supported = GpuPresentBridge.isPlatformSupported;
    return ListenableBuilder(
      listenable: GpuResampleConfigStore.instance,
      builder: (context, _) {
        final store = GpuResampleConfigStore.instance;
        final config = store.config;
        return SettingsSection(
          title: 'GPU 缩放与灰阶',
          icon: AppGlyphs.sliders,
          children: [
            if (!supported)
              const SettingsNoticeCard(
                text: '当前平台未启用桌面 GPU 硬件重采样路径，以下选项将在 Windows / macOS 桌面端生效。',
              ),
            SettingsCardGroup(
              seed: expressiveBlobSeed('gpu_resample_controls_group'),
              children: [
                SettingsSwitchTile(
                  title: '无振铃面积缩小（AreaBox）',
                  subtitle: '高倍率缩小时改用无负瓣面积平均，抑制日文小字、注音与细网点边缘振铃',
                  icon: AppGlyphs.aspectRatio,
                  badgeShape: ExpressiveButtonShape.clover4Leaf,
                  badgeTone: ExpressiveTone.primary,
                  disabled: !supported,
                  value: config.filterMode == GpuResampleFilterMode.areaBox,
                  onChanged: (enabled) {
                    store.update(
                      config.copyWith(
                        filterMode: enabled
                            ? GpuResampleFilterMode.areaBox
                            : GpuResampleFilterMode.lanczos3,
                      ),
                    );
                  },
                ),
                SettingsSwitchTile(
                  title: '线性光网点抗锯齿',
                  subtitle: '在物理线性光空间生成 Mipmap，减轻高密度黑白网点缩小时发灰或明度漂移',
                  icon: AppGlyphs.contrast,
                  badgeShape: ExpressiveButtonShape.puffyDiamond,
                  badgeTone: ExpressiveTone.secondary,
                  disabled: !supported,
                  value: config.linearLightMipmaps,
                  onChanged: (enabled) {
                    store.update(config.copyWith(linearLightMipmaps: enabled));
                  },
                ),
                SettingsDropdownTile<GpuLumaGammaPreset>(
                  title: '灰阶 ICC Gamma 校正',
                  subtitle: '对单通道灰阶页（R8）按 Gamma 映射到 sRGB，修正偏亮或偏暗的扫描件',
                  icon: AppGlyphs.gradient,
                  badgeShape: ExpressiveButtonShape.softBurst,
                  badgeTone: ExpressiveTone.tertiary,
                  value: config.lumaGamma,
                  values: GpuLumaGammaPreset.values,
                  labelOf: (preset) => preset.label,
                  onChanged: (preset) {
                    if (!supported) return;
                    store.update(config.copyWith(lumaGamma: preset));
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
