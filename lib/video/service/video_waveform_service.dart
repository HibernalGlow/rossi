import 'package:venire_media_player/venire_media_player.dart' as player;
import 'package:zephyr/video/rossi_media_player_adapter.dart';

export 'package:venire_media_player/venire_media_player.dart'
    show VideoWaveformDecoder, VideoWaveformStrip;

class VideoWaveformService {
  VideoWaveformService._();

  static player.VideoWaveformService get instance {
    ensureRossiMediaPlayerConfigured();
    return player.VideoWaveformService.instance;
  }

  static player.VideoWaveformService create({int targetBins = 180}) {
    ensureRossiMediaPlayerConfigured();
    return player.VideoWaveformService(targetBins: targetBins);
  }
}
