import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/async/worker_pool.dart';
import 'package:zephyr/util/error_filter.dart';

export 'package:zephyr/page/comic_info/bloc/get_comic_info_event.dart';
export 'package:zephyr/page/comic_info/bloc/get_comic_info_state.dart';

class GetComicInfoBloc extends Bloc<GetComicInfoEvent, GetComicInfoState> {
  GetComicInfoBloc() : super(const GetComicInfoState()) {
    // 编辑返回后的刷新必须生效；最新一次请求覆盖旧结果。
    on<GetComicInfoEvent>(_fetchComicInfo, transformer: restartable());
  }

  Future<void> _fetchComicInfo(
    GetComicInfoEvent event,
    Emitter<GetComicInfoState> emit,
  ) async {
    try {
      emit(state.copyWith(status: GetComicInfoStatus.initial));

      late normal.NormalComicAllInfo normalComicInfo;
      late String resolvedComicId;
      dynamic comicInfo;

      if (event.type == ComicEntryType.download) {
        final loaded = await runInIsolate(
          loadDownloadComicInfoInIsolate,
          DownloadComicInfoTask(
            storeRef: objectbox.store.reference,
            uniqueKey: '${event.from}:${event.comicId}',
          ),
        );
        if (loaded.record != null && loaded.normalInfo != null) {
          comicInfo = loaded.record;
          normalComicInfo = loaded.normalInfo!;
          resolvedComicId = loaded.record!.comicId;
        }
      }

      if (comicInfo == null) {
        final pluginResult = await getComicDetailByPlugin(
          event.comicId,
          event.from,
          extern: event.extern,
        );
        comicInfo = pluginResult.source;
        normalComicInfo = pluginResult.normalInfo;
        resolvedComicId = pluginResult.comicId;
      }

      emit(
        state.copyWith(
          status: GetComicInfoStatus.success,
          allInfo: normalComicInfo,
          comicInfo: comicInfo,
          comicId: resolvedComicId,
        ),
      );
    } catch (e, s) {
      logger.e(e, stackTrace: s);
      emit(
        state.copyWith(
          status: GetComicInfoStatus.failure,
          result: normalizeSearchErrorMessage(e),
        ),
      );
    }
  }
}
