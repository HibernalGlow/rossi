import 'package:flutter/material.dart';
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show MediaPlayerBackendKind, VideoPageSettings, VideoPageTarget;

class VideoPageSurface extends StatelessWidget {
  const VideoPageSurface({
    super.key,
    required this.target,
    required this.labels,
    this.settings = const player.VideoPageSettings(),
    this.materializer,
    this.progressStore,
    this.backend,
    this.onListEnded,
    this.onFullscreen,
    this.onActiveChanged,
    this.onScreenshotTaken,
    this.active = true,
    this.fit = BoxFit.contain,
  });

  final player.VideoPageTarget target;
  final player.VideoLabels labels;
  final player.VideoPageSettings settings;
  final player.VideoMaterializer? materializer;
  final player.VideoProgressStore? progressStore;
  final player.MediaPlayerBackend? backend;
  final VoidCallback? onListEnded;
  final VoidCallback? onFullscreen;
  final ValueChanged<bool>? onActiveChanged;
  final ValueChanged<String>? onScreenshotTaken;
  final bool active;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    ensureRossiMediaPlayerConfigured();
    return player.VideoPageSurface(
      target: target,
      labels: labels,
      settings: settings,
      materializer: materializer,
      progressStore: progressStore,
      screenshotDirResolver: getFilePath,
      icons: rossiVideoControlIcons(),
      backend:
          backend ??
          rossiMediaPlayerBackend(
            kind: settings.playerBackend,
            hardwareDecode: settings.hardwareDecode,
            deinterlace: settings.deinterlace,
          ),
      onListEnded: onListEnded,
      onFullscreen: onFullscreen,
      onActiveChanged: onActiveChanged,
      onScreenshotTaken: onScreenshotTaken,
      active: active,
      fit: fit,
    );
  }
}
