import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/util/async/worker_pool.dart';

/// 在后台 isolate 内解析已下载章节的图片列表，切章时不阻塞 UI 线程。
Future<NormalComicEpInfo> getPluginInfoFromLocal(
  String pluginId,
  String comicId,
  int epsId,
) async {
  final resolvedPluginId = pluginId.trim();
  if (resolvedPluginId.isEmpty) {
    throw StateError('pluginId 不能为空');
  }

  final storeRef = objectbox.store.reference;
  final epInfo = await runInIsolate(
    readLocalChapterInIsolate,
    LocalChapterReadTask(
      storeRef: storeRef,
      pluginId: resolvedPluginId,
      comicId: comicId,
      epsId: epsId,
    ),
  );

  logger.d(
    'getPluginInfoFromLocal: epsId=$epsId, '
    'epId=${epInfo.epId}, epName=${epInfo.epName}, '
    'imageCount=${epInfo.docs.length}, '
    'firstPath=${epInfo.docs.isNotEmpty ? epInfo.docs.first.path : ''}',
  );

  return epInfo;
}
