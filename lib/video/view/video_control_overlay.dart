import 'package:flutter/material.dart';
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show VideoLabels, VideoPanelController, kPlaybackRatePresets;

class VideoControlOverlay extends StatelessWidget {
  const VideoControlOverlay({
    super.key,
    required this.snapshot,
    required this.controller,
    required this.labels,
    required this.onTogglePin,
    required this.pinned,
    required this.panelsOpen,
    this.waveform = player.VideoWaveformStrip.empty,
    this.framePreview,
    this.filter,
    this.onFilterChanged,
    this.subtitleStyle,
    this.onSubtitleStyleChanged,
    this.onScreenshot,
    this.onFullscreen,
    this.onTogglePip,
    this.onOpenInfo,
    this.onSubtitleSelected,
    this.extraSubtitleTracks = const <player.VideoMediaTrack>[],
    this.audioOnlyAvailable = true,
    this.progressUpdates = true,
    this.controlUpdates,
    this.embedded = false,
    this.onScrubChanged,
  });

  final player.ReaderVideoSnapshot snapshot;
  final player.ReaderVideoController controller;
  final player.VideoLabels labels;
  final VoidCallback onTogglePin;
  final bool pinned;
  final player.VideoPanelController panelsOpen;
  final player.VideoWaveformStrip waveform;
  final player.VideoFramePreviewProvider? framePreview;
  final player.VideoFilterState? filter;
  final ValueChanged<player.VideoFilterState>? onFilterChanged;
  final player.VideoSubtitleStyle? subtitleStyle;
  final ValueChanged<player.VideoSubtitleStyle>? onSubtitleStyleChanged;
  final Future<void> Function()? onScreenshot;
  final VoidCallback? onFullscreen;
  final VoidCallback? onTogglePip;
  final VoidCallback? onOpenInfo;
  final ValueChanged<String?>? onSubtitleSelected;
  final List<player.VideoMediaTrack> extraSubtitleTracks;
  final bool audioOnlyAvailable;
  final bool progressUpdates;
  final Listenable? controlUpdates;
  final bool embedded;
  final ValueChanged<bool>? onScrubChanged;

  @override
  Widget build(BuildContext context) {
    ensureRossiMediaPlayerConfigured();
    return player.VideoControlOverlay(
      snapshot: snapshot,
      controller: controller,
      labels: labels,
      onTogglePin: onTogglePin,
      pinned: pinned,
      panelsOpen: panelsOpen,
      waveform: waveform,
      framePreview: framePreview,
      filter: filter,
      onFilterChanged: onFilterChanged,
      subtitleStyle: subtitleStyle,
      onSubtitleStyleChanged: onSubtitleStyleChanged,
      onScreenshot: onScreenshot,
      onFullscreen: onFullscreen,
      onTogglePip: onTogglePip,
      onOpenInfo: onOpenInfo,
      onSubtitleSelected: onSubtitleSelected,
      extraSubtitleTracks: extraSubtitleTracks,
      audioOnlyAvailable: audioOnlyAvailable,
      progressUpdates: progressUpdates,
      controlUpdates: controlUpdates,
      embedded: embedded,
      onScrubChanged: onScrubChanged,
      icons: rossiVideoControlIcons(),
    );
  }
}
