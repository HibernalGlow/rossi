import 'dart:async';

import 'package:flutter/material.dart';
import 'package:venire_contracts/venire_contracts.dart'
    show ReaderPlaybackHandoff;
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show
        MediaPlayerBackendKind,
        MediaPlaylistItem,
        VideoPageSettings,
        VideoPageTarget,
        VideoSurfacePortal,
        VideoSurfacePortalController,
        VideoSurfacePortalSlot;

class VideoPageSurface extends StatelessWidget {
  const VideoPageSurface({
    super.key,
    required this.target,
    required this.labels,
    this.settings = const player.VideoPageSettings(),
    this.materializer,
    this.playlist = const [],
    this.currentPlaylistIndex = -1,
    this.onPlaylistItemRequested,
    this.progressStore,
    this.backend,
    this.onListEnded,
    this.onFullscreen,
    this.onActiveChanged,
    this.onScreenshotTaken,
    this.active = true,
    this.fit = BoxFit.contain,
    this.playbackHandoff,
  });

  final player.VideoPageTarget target;
  final player.VideoLabels labels;
  final player.VideoPageSettings settings;
  final player.VideoMaterializer? materializer;
  final List<player.MediaPlaylistItem> playlist;
  final int currentPlaylistIndex;
  final FutureOr<void> Function(int index, player.MediaPlaylistItem item)?
  onPlaylistItemRequested;
  final player.VideoProgressStore? progressStore;
  final player.MediaPlayerBackend? backend;
  final VoidCallback? onListEnded;
  final VoidCallback? onFullscreen;
  final ValueChanged<bool>? onActiveChanged;
  final ValueChanged<String>? onScreenshotTaken;
  final bool active;
  final BoxFit fit;
  final ReaderPlaybackHandoff? playbackHandoff;

  @override
  Widget build(BuildContext context) {
    ensureRossiMediaPlayerConfigured();
    return player.VideoPageSurface(
      target: target,
      labels: labels,
      settings: settings,
      materializer: materializer ?? rossiVideoMaterializer,
      cacheDirectoryResolver: rossiVideoCacheDirectory,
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
      onBackendChanged: backend == null
          ? (kind) => unawaited(
              player.VideoSettingsStore.instance.save(
                player.VideoSettingsStore.current.value.copyWith(
                  playerBackend: kind,
                ),
              ),
            )
          : null,
      playlist: playlist,
      currentPlaylistIndex: currentPlaylistIndex,
      onPlaylistItemRequested: onPlaylistItemRequested,
      onListEnded: onListEnded,
      onFullscreen: onFullscreen,
      onActiveChanged: onActiveChanged,
      onScreenshotTaken: onScreenshotTaken,
      active: active,
      fit: fit,
      playbackHandoff: playbackHandoff,
    );
  }
}
