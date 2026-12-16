import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/download/download_service_manager.dart';

/// 读取已下载章节的图片列表。
///
/// 本地下载记录读取与 `chapters` JSON 解析全部在后台 isolate 完成；
/// 本机没有这一章时自动回退到 `breeze-server` 的下载库（服务端按 order 定位
/// 章节），因此缓存图片的阶段可以完全不依赖插件运行时。
Future<NormalComicEpInfo> getPluginInfoFromLocal(
  String pluginId,
  String comicId,
  int epsId,
) {
  return DownloadServiceManager.instance.readLocalChapter(
    pluginId: pluginId,
    comicId: comicId,
    epsId: epsId,
  );
}
