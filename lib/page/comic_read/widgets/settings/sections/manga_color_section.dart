import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:venire_media_ai/venire_media_ai.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireSwitchListTile, M3EProgressIndicator;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/real_sr/service/denoise_model_download.dart';
import 'package:zephyr/page/setting/real_sr/service/manga_colorizer.dart';
import 'package:zephyr/page/setting/real_sr/widgets/image_processing/processing_settings_card.dart';
import 'package:zephyr/icons/icons.dart';

class MangaColorSection extends StatefulWidget {
  const MangaColorSection({super.key});
  @override
  State<MangaColorSection> createState() => _MangaColorSectionState();
}

class _MangaColorSectionState extends State<MangaColorSection> {
  final _download = MangaColorizer.downloads;
  MangaColorOptions _options = const MangaColorOptions();
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _download.addListener(_changed);
    MangaColorizer.changes.addListener(_changed);
    MangaColorizer.failed.addListener(_changed);
    unawaited(_load());
    unawaited(_download.refresh());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final value = await MangaColorOptions.load();
    if (mounted) {
      setState(() {
        _options = value;
        _loading = false;
      });
    }
  }

  Future<void> _save(MangaColorOptions value) async {
    setState(() => _options = value);
    await value.save();
  }

  @override
  void dispose() {
    _download.removeListener(_changed);
    MangaColorizer.changes.removeListener(_changed);
    MangaColorizer.failed.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProcessingSettingsCard(
    title: t.realSr.mangaColor,
    icon: Icons.palette_outlined,
    description: t.realSr.mangaColorHint,
    status: MangaColorizer.failed.value
        ? t.realSr.mangaFailed
        : _loading
        ? t.reader.loadingSettings
        : _options.enabled
        ? t.common.enabled
        : t.common.disabled,
    children: [
      if (!_loading)
        VenireSwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const GlyphIcon(AppGlyphs.wand),
          title: Text(t.realSr.mangaColor),
          subtitle: Text(t.realSr.mangaColorHint),
          value: _options.enabled,
          onChanged: (enabled) => _save(_options.copyWith(enabled: enabled)),
        ),
      VenireSwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t.realSr.mangaMono),
        value: _options.monochromeOnly,
        onChanged: (value) => _save(_options.copyWith(monochromeOnly: value)),
      ),
      ProcessingSlider(
        title: t.realSr.mangaChroma,
        value: _options.chroma,
        min: 0,
        max: 100,
        labelOf: (v) => '$v%',
        onChanged: (v) => _save(_options.copyWith(chroma: v)),
      ),
      ProcessingSlider(
        title: t.realSr.mangaLight,
        value: _options.light,
        min: 0,
        max: 25,
        labelOf: (v) => '$v%',
        onChanged: (v) => _save(_options.copyWith(light: v)),
      ),
      Text(
        _download.phase == DenoiseDownloadPhase.checking
            ? t.reader.loadingSettings
            : _download.installedBytes > 0
            ? t.realSr.modelReady
            : t.realSr.modelNotDownloaded,
      ),
      if (_download.phase == DenoiseDownloadPhase.downloading ||
          _download.phase == DenoiseDownloadPhase.verifying)
        M3EProgressIndicator.linear(value: _download.progress),
      Wrap(
        spacing: 8,
        children: [
          FilledButton.icon(
            onPressed: _download.busy
                ? null
                : () => unawaited(_download.download()),
            icon: const Icon(Icons.download),
            label: Text(
              _download.installedBytes > 0
                  ? t.realSr.redownload
                  : t.realSr.downloadModel,
            ),
          ),
          if (_download.installedBytes > 0)
            OutlinedButton(
              onPressed: _download.busy
                  ? null
                  : () => unawaited(_download.delete()),
              child: Text(t.realSr.removeModel),
            ),
          TextButton(
            onPressed: () => launchUrl(
              MangaColorizerCatalog.generator.licenseUri,
              mode: LaunchMode.externalApplication,
            ),
            child: Text(MangaColorizerCatalog.generator.license),
          ),
        ],
      ),
      if (_download.error != null)
        Text(
          _download.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      Text(
        '\${MangaColorizerCatalog.generator.attribution} · \${MangaColorizerCatalog.generator.revision}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
