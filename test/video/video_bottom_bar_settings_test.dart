import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/video/rossi_media_player_adapter.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/video/view/video_page_surface.dart';

void main() {
  test('旧视频设置升级后默认融合底栏', () {
    expect(const VideoSettings().integrateControlsWithBottomBar, isTrue);
    final legacy = VideoSettings.parse('pinned=true;autoPlay=false');
    expect(legacy.integrateControlsWithBottomBar, isTrue);
    expect(legacy.playerBackend, MediaPlayerBackendKind.rossi);
  });

  test('融合开关跨存取保持，修改其它播放设置不重置它', () {
    const settings = VideoSettings(
      integrateControlsWithBottomBar: false,
      controlsPinned: true,
      volumePercent: 60,
    );
    final restored = VideoSettings.parse(settings.encode());
    expect(restored.integrateControlsWithBottomBar, isFalse);
    expect(restored.controlsPinned, isTrue);
    expect(restored.volumePercent, 60);
    expect(
      restored.copyWith(maxRate: 4).integrateControlsWithBottomBar,
      isFalse,
    );
    expect(
      restored
          .copyWith(integrateControlsWithBottomBar: true)
          .integrateControlsWithBottomBar,
      isTrue,
    );
  });

  test('播放器后端默认保持 Rossi 原生，切换可持久化且解析正确 backend', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const store = VideoSettingsStore(key: 'rossi.video.settings.test');
    final initial = await store.load();
    expect(initial.playerBackend, MediaPlayerBackendKind.rossi);
    expect(
      VideoSettingsStore.selectedBackend.value,
      MediaPlayerBackendKind.rossi,
    );

    final rossiBackend = rossiMediaPlayerBackend(kind: initial.playerBackend);
    expect(rossiBackend.backendId, 'rossi.mpv');

    await store.save(
      initial.copyWith(playerBackend: MediaPlayerBackendKind.fushi),
    );
    expect(
      VideoSettingsStore.selectedBackend.value,
      MediaPlayerBackendKind.fushi,
    );
    final reloaded = await store.load();
    expect(reloaded.playerBackend, MediaPlayerBackendKind.fushi);
    final selectedFushi = rossiMediaPlayerBackend(kind: reloaded.playerBackend);
    expect(selectedFushi.backendId, 'fushi.video_player');
    expect(selectedFushi, isA<player.FushiExtractedMediaBackend>());

    await store.save(
      reloaded.copyWith(playerBackend: MediaPlayerBackendKind.rossi),
    );
    final selectedRossi = rossiMediaPlayerBackend(
      kind: (await store.load()).playerBackend,
    );
    expect(selectedRossi.backendId, 'rossi.mpv');
    expect(selectedRossi, isA<player.MpvMediaPlayerBackend>());
    expect(player.MediaPlayerBackendKind.parse('unknown'), MediaPlayerBackendKind.rossi);
  });

  testWidgets('VideoSettingsStore 从 Rossi→Fushi→Rossi 持久化切换真实重建活动 VideoPageSurface transport 与 controller', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const store = VideoSettingsStore();
    await store.load();
    expect(VideoSettingsStore.current.value.playerBackend, MediaPlayerBackendKind.rossi);

    final tmpDir = Directory.systemTemp.createTempSync('rossi-backend-switch');
    final videoFile = File('${tmpDir.path}/sample.mp4')..writeAsBytesSync(<int>[1, 2]);
    final lifecycleEvents = <String>[];
    final notifiers = <ChangeNotifier>[];
    addTearDown(() {
      if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      for (final n in notifiers) {
        n.dispose();
      }
    });

    player.MediaPlayerBackend makeBackend(String id) => _SwitchTestBackend(
      backendId: id,
      events: lifecycleEvents,
      notifiers: notifiers,
    );

    final target = VideoPageTarget(
      sourcePath: tmpDir.path,
      entryName: 'sample.mp4',
      pageIndex: 0,
      progressKey: 'rossi-settings-switch-test',
      resolveDirectPath: () async => videoFile.path,
      readBytes: () async => null,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<VideoSettings>(
            valueListenable: VideoSettingsStore.current,
            builder: (context, settings, _) => VideoPageSurface(
              target: target,
              labels: videoLabels(),
              backend: settings.playerBackend == MediaPlayerBackendKind.rossi
                  ? makeBackend('rossi.test')
                  : makeBackend('fushi.test'),
              settings: VideoPageSettings(
                autoplay: false,
                playerBackend: settings.playerBackend,
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> waitForBackend(String expectedId) async {
      for (var i = 0; i < 40; i++) {
        if (ActiveVideoScope.instance.controller?.snapshot.backendId ==
            expectedId) {
          return;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    await tester.pump();
    await waitForBackend('rossi.test');
    final firstController = ActiveVideoScope.instance.controller;
    expect(firstController?.snapshot.backendId, 'rossi.test');
    expect(lifecycleEvents, contains('open:rossi.test'));

    await store.save(
      VideoSettingsStore.current.value.copyWith(
        playerBackend: MediaPlayerBackendKind.fushi,
      ),
    );
    await tester.pump();
    await waitForBackend('fushi.test');
    final secondController = ActiveVideoScope.instance.controller;
    expect(secondController, isNotNull);
    expect(identical(firstController, secondController), isFalse);
    expect(secondController?.snapshot.backendId, 'fushi.test');
    expect(lifecycleEvents, contains('close:rossi.test'));
    expect(lifecycleEvents, contains('open:fushi.test'));

    await store.save(
      VideoSettingsStore.current.value.copyWith(
        playerBackend: MediaPlayerBackendKind.rossi,
      ),
    );
    await tester.pump();
    await waitForBackend('rossi.test');
    final thirdController = ActiveVideoScope.instance.controller;
    expect(thirdController, isNotNull);
    expect(identical(secondController, thirdController), isFalse);
    expect(thirdController?.snapshot.backendId, 'rossi.test');
    expect(lifecycleEvents, contains('close:fushi.test'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(seconds: 1));
  });
}

class _SwitchTestBackend implements player.MediaPlayerBackend {
  const _SwitchTestBackend({
    required this.backendId,
    required this.events,
    required this.notifiers,
  });

  @override
  final String backendId;
  final List<String> events;
  final List<ChangeNotifier> notifiers;

  @override
  player.MediaBackendCapabilities get capabilities =>
      const player.MediaBackendCapabilities();

  @override
  player.VideoTransport createTransport() {
    final state = ChangeNotifier();
    notifiers.add(state);
    return player.FushiHostVideoTransport(
      player.FushiVideoControllerPort(
        listenable: state,
        readIsPlaying: () => false,
        readPositionMs: () => 0,
        readDurationMs: () => 15000,
        readSpeed: () => 1.0,
        readSubtitleDelayMs: () => 0,
        onOpen: (
          _, {
          resumeAt,
          autoplay = true,
          hardwareDecode = true,
          deinterlace = false,
          headers = const {},
        }) async => events.add('open:$backendId'),
        onClose: () async => events.add('close:$backendId'),
        onPlay: () async {},
        onPause: () async {},
        onSeekMs: (_) async {},
      ),
    );
  }
}
