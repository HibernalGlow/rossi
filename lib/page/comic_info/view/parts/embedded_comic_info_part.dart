part of '../comic_info.dart';

/// 原位详情复用同一套加载、章节与下载状态；关闭只作用于所在展墙。
class EmbeddedComicInfo extends StatelessWidget {
  const EmbeddedComicInfo({
    super.key,
    required this.comicId,
    required this.from,
    required this.type,
    required this.onClose,
    this.extern,
    this.collectionTargetId,
    this.collectionTargetName,
  });
  final String comicId;
  final String from;
  final ComicEntryType type;
  final VoidCallback onClose;
  final Map<String, dynamic>? extern;
  final String? collectionTargetId;
  final String? collectionTargetName;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => StringSelectCubit()),
      BlocProvider(
        create: (context) => GetComicInfoBloc(context.read<StringSelectCubit>())
          ..add(
            GetComicInfoEvent(
              comicId: comicId,
              from: from.trim(),
              type: type,
              extern: extern,
            ),
          ),
      ),
    ],
    child: _ComicInfo(
      comicId: comicId,
      type: type,
      from: from.trim(),
      onClose: onClose,
      extern: extern,
      collectionTargetId: collectionTargetId,
      collectionTargetName: collectionTargetName,
    ),
  );
}
