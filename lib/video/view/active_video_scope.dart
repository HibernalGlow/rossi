import 'package:flutter/foundation.dart';
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show
        ActiveVideoScope,
        MediaFormatSyncCallback,
        MediaPlayerBackendKind,
        VideoSettings;

class VideoSettingsStore {
  const VideoSettingsStore({this.key = 'rossi.video.settings'});

  final String key;
  static const VideoSettingsStore instance = VideoSettingsStore();

  static ValueNotifier<bool> get integrateControlsWithBottomBar =>
      player.VideoSettingsStore.integrateControlsWithBottomBar;

  static ValueNotifier<player.MediaPlayerBackendKind> get selectedBackend =>
      player.VideoSettingsStore.selectedBackend;

  static ValueNotifier<player.VideoSettings> get current =>
      player.VideoSettingsStore.current;

  Future<player.VideoSettings> load() {
    ensureRossiMediaPlayerConfigured();
    return player.VideoSettingsStore(key: key).load();
  }

  Future<void> save(player.VideoSettings settings) {
    ensureRossiMediaPlayerConfigured();
    return player.VideoSettingsStore(key: key).save(settings);
  }
}

player.VideoLabels videoLabels() => rossiVideoLabels();
