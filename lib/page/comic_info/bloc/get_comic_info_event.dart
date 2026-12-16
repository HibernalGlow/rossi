import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:zephyr/type/enum.dart';

part 'get_comic_info_event.freezed.dart';

/// 详情 bloc 事件基类：除了详情请求，还有已读表变更等内部刷新事件。
abstract class GetComicInfoBlocEvent {
  const GetComicInfoBlocEvent();
}

@freezed
abstract class GetComicInfoEvent extends GetComicInfoBlocEvent
    with _$GetComicInfoEvent {
  const GetComicInfoEvent._();

  const factory GetComicInfoEvent({
    required String comicId,
    required String from,
    required ComicEntryType type,
    Map<String, dynamic>? extern,
  }) = _GetComicInfoEvent;
}
