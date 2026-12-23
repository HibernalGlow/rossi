part of 'reader_settings_sheet.dart';

/// 「画面」这一排：改变的是**像素本身** —— 放大、滤镜、墨水屏、动画、
/// 哪些后缀算图 / 算视频。与「界面」那一排的分工判据是：
/// 关掉这一排的开关，画面上的内容就变了；关掉那一排，内容一个像素没动。
class _ReaderSettingsPictureTab extends StatelessWidget {
  const _ReaderSettingsPictureTab();

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final effective = context.watchTargetReadSetting();
    final spacing = isCompact ? 12.0 : 16.0;
    final tuningActiveCount = [
      effective.autoTrimPageMargins,
      effective.noAnimation,
      effective.readFilterEnabled,
      effective.einkOptimization,
    ].where((enabled) => enabled).length;

    return _SettingsTabContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SuperResolutionSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: t.reader.aiJpegDenoise,
              icon: AppGlyphs.wand,
              child: const ImageDenoiseSection(),
            )
          else
            const ImageDenoiseSection(),
          const MangaColorSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: t.reader.tuningSection,
              icon: AppGlyphs.sliders,
              summary: tuningActiveCount > 0
                  ? '已启用 $tuningActiveCount 项'
                  : '默认',
              child: const ImageTuningSection(),
            )
          else
            const ImageTuningSection(),
          SizedBox(height: spacing),
          if (isCompact)
            ListenableBuilder(
              listenable: GpuResampleConfigStore.instance,
              builder: (context, _) {
                final active =
                    GpuResampleConfigStore.instance.config.activeFeatureCount;
                return SettingsFoldout(
                  title: 'GPU 缩放与灰阶',
                  icon: AppGlyphs.aspectRatio,
                  summary: active > 0 ? '已启用 $active 项' : '默认',
                  child: const GpuResampleSection(),
                );
              },
            )
          else
            const GpuResampleSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: '媒体格式',
              icon: AppGlyphs.photos,
              child: const _MediaFormatSection(),
            )
          else
            const _MediaFormatSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: '视频播放',
              icon: AppGlyphs.motion,
              child: const _VideoSection(),
            )
          else
            const _VideoSection(),
        ],
      ),
    );
  }
}
