import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show
        BindingVideoAction,
        kVideoActionIds,
        remapPageTurnToSeekWhenSeekMode,
        resetVideoSubtitleActionState,
        unawaitedSeek;

bool dispatchVideoAction(String actionId) {
  ensureRossiMediaPlayerConfigured();
  return player.dispatchVideoAction(
    actionId,
    screenshotDirResolver: getFilePath,
  );
}
