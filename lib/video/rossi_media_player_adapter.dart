/// Rossi host wiring for the shared `venire_media_player` package.
library;

import 'package:path/path.dart' as p;
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/src/rust/api/local.dart';
import 'package:zephyr/src/rust/frb_generated.dart' show RustLib;
import 'package:zephyr/util/storage/get_path.dart';

Future<String> rossiVideoCacheDirectory() async =>
    p.join(await getCachePath(), 'video');

final rossiVideoMaterializer = player.VideoMaterializer(
  rootDirectoryProvider: rossiVideoCacheDirectory,
);

final rossiVideoPosterService = player.VideoPosterService(
  cacheDirResolver: () async =>
      p.join(await rossiVideoCacheDirectory(), 'posters'),
);

bool _configured = false;

/// Registers Rossi's native waveform decoder, screenshot directory, and Rust
/// media-format sync callback onto `venire_media_player` (idempotent).
void ensureRossiMediaPlayerConfigured() {
  if (_configured) return;
  _configured = true;
  player.VideoWaveformService.defaultDecoder = localVideoWavePeaks;
  player.VideoScreenshotPaths.defaultDirectoryResolver = getFilePath;
  player.VideoSettingsStore.onMediaFormatsChanged =
      ({
        required List<String> image,
        required List<String> video,
        required List<String> extraVideo,
      }) {
        if (!RustLib.instance.initialized) return;
        mediaFormatsSet(image: image, video: video, extraVideo: extraVideo);
      };
}

/// Resolves Rossi's selected playback backend (`MediaPlayerBackendKind.rossi` by default,
/// or `MediaPlayerBackendKind.fushi` preferring any registered live Fushi controller port).
player.MediaPlayerBackend rossiMediaPlayerBackend({
  player.MediaPlayerBackendKind kind = player.MediaPlayerBackendKind.rossi,
  bool hardwareDecode = true,
  bool deinterlace = false,
}) {
  ensureRossiMediaPlayerConfigured();
  return player.resolveMediaPlayerBackend(
    kind: kind,
    hardwareDecode: hardwareDecode,
    deinterlace: deinterlace,
  );
}

player.VideoControlIcons rossiVideoControlIcons() => player.VideoControlIcons(
  playPauseBuilder: (playing) =>
      MorphingGlyph(on: playing, builder: AppGlyphs.playPause),
  skipPrevious: const GlyphIcon(AppGlyphs.skipPrevious),
  skipNext: const GlyphIcon(AppGlyphs.skipNext),
  fullscreen: const GlyphIcon(AppGlyphs.fullscreen),
  pinBuilder: (pinned) => AnimatedGlyphIcon(AppGlyphs.pin, filled: pinned),
  more: const GlyphIcon(AppGlyphs.more),
);

player.VideoLabels rossiVideoLabels() => player.VideoLabels(
  play: t.video.play,
  switchToRossi: t.video.playerBackendRossi,
  switchToFushi: t.video.playerBackendFushi,
  pause: t.video.pause,
  backward: t.video.backward,
  forward: t.video.forward,
  loop: t.video.loop,
  loopSingle: t.video.loopSingle,
  loopOff: t.video.loopOff,
  speed: t.video.speed,
  volume: t.video.volume,
  subtitles: t.video.subtitles,
  subtitleOff: t.video.subtitleOff,
  filters: t.video.filters,
  resetFilters: t.video.resetFilters,
  abLoop: t.video.abLoop,
  abClear: t.video.abClear,
  screenshot: t.video.screenshot,
  audioOnly: t.video.audioOnly,
  seekMode: t.video.seekMode,
  fullscreen: t.video.fullscreen,
  pin: t.video.pin,
  unpin: t.reader.unpinBottomBar,
  info: t.video.info,
  frameStepForward: t.video.frameStepForward,
  frameStepBackward: t.video.frameStepBackward,
  pip: t.video.pip,
  audio: t.video.audio,
  audioOff: t.video.audioOff,
  more: t.common.more,
  muted: t.video.muted,
  brightness: t.video.brightness,
  contrast: t.video.contrast,
  saturation: t.video.saturation,
  reset: t.video.reset,
  subSize: t.video.subSize,
  subBg: t.video.subBg,
  subBottom: t.video.subBottom,
  subLargeYellow: t.video.subLargeYellow,
  cannotPlay: t.video.cannotPlay,
  noBytes: t.video.noBytes,
  notAvailable: t.video.notAvailable,
  duration: t.video.duration,
  position: t.video.position,
  size: t.video.size,
  rotation: t.video.rotation,
  dar: t.video.dar,
  fps: t.video.fps,
  bitrate: t.video.bitrate,
  videoCodec: t.video.videoCodec,
  audioCodec: t.video.audioCodec,
  avDrift: t.video.avDrift,
  loopMode: t.video.loopMode,
  playbackRate: t.video.playbackRate,
  abRange: t.video.abRange,
  sidecarSubtitles: t.video.sidecarSubtitles,
);
