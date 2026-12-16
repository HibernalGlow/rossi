import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/page/discover/service/discover_tab_scope.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/comic/comic_card_badge_policy.dart';
import 'package:zephyr/util/comic/favorite_artist_matcher.dart';
import 'package:zephyr/util/comic/favorite_tag_matcher.dart';
import 'package:zephyr/util/storage/path_util.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/comic_simplify_entry/favorite_tag_badge.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

class ComicEntryWidget extends StatelessWidget {
  const ComicEntryWidget({
    super.key,
    required this.comic,
    this.type = ComicEntryType.normal,
    this.refresh,
    this.pictureType,
  });

  final UnifiedComicListItem comic;
  final ComicEntryType type;
  final VoidCallback? refresh;
  final PictureType? pictureType;

  static const double _coverWidth = 100;
  static const double _coverHeight = 133;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.calm;
    final m = context.calmMetrics;
    final statText = _buildStatText();
    final globalSetting = context.watch<GlobalSettingCubit>().state;
    final favoriteSetting = globalSetting.favoriteArtistSetting;
    final buckets = comic.favoriteArtistBuckets;
    final matchResult = favoriteSetting.highlightEnabled
        ? FavoriteArtistMatcher.match(
            title: comic.title,
            artistTags: buckets.artistTags,
            circleTags: buckets.circleTags,
            favoriteArtists: favoriteSetting.artists,
            circleMode: favoriteSetting.circleMode,
          )
        : null;
    final isFavoriteArtist = matchResult?.isMatched ?? false;
    final favoriteTagSetting = globalSetting.favoriteTagSetting;
    final tagCandidates = <String>[
      for (final group in comic.metadata)
        ...group.value.map((v) => v.toString()),
      if (comic.subtitle.trim().isNotEmpty) comic.subtitle.trim(),
    ];
    final tagMatchResult =
        ComicCardBadgePolicy(
          favoriteTagBadgeEnabled:
              globalSetting.comicCardSetting.favoriteTagBadgeEnabled,
        ).showFavoriteTagBadge(
          highlightEnabled: favoriteTagSetting.highlightEnabled,
        )
        ? FavoriteTagMatcher.match(
            tags: tagCandidates,
            title: comic.title,
            favoriteTags: favoriteTagSetting.tags,
          )
        : FavoriteTagMatchResult.notMatched;
    final isFavoriteTag = tagMatchResult.isMatched;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (isLocalComicSource(comic.from, comic.id)) {
          context.pushRoute(
            ComicReadRoute(
              comicId: comic.id,
              order: 0,
              from: 'local',
              epsNumber: 1,
              type: type == ComicEntryType.normal
                  ? ComicEntryType.normal
                  : ComicEntryType.history,
              comicInfo: comic.id,
              stringSelectCubit: StringSelectCubit(),
            ),
          );
          return;
        }
        final tabs = DiscoverTabScope.maybeOf(context);
        if (tabs != null) {
          tabs.openComicInfo(
            comicId: comic.id,
            from: comic.from,
            title: comic.title,
            coverUrl: comic.cover.url,
            coverPath: comic.cover.cachePath,
          );
          return;
        }
        context.pushRoute(
          ComicInfoRoute(comicId: comic.id, type: type, from: comic.from),
        );
      },
      onLongPress: type == ComicEntryType.normal
          ? null
          : () => _showDeleteDialog(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isFavoriteArtist
                ? theme.colorScheme.error
                : isFavoriteTag
                ? theme.colorScheme.tertiary
                : theme.colorScheme.outlineVariant,
            width: (isFavoriteArtist || isFavoriteTag) ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                bottomLeft: Radius.circular(12),
              ),
              child: Stack(
                children: [
                  CoverWidget(
                    fileServer: comic.cover.url,
                    path: comic.cover.cachePath,
                    id: comic.id,
                    pictureType: pictureType ?? PictureType.cover,
                    from: comic.from,
                    roundedCorner: false,
                    width: _coverWidth,
                    height: _coverHeight,
                  ),
                  if (isFavoriteArtist || isFavoriteTag)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isFavoriteArtist)
                            FavoriteArtistBadge(
                              artistName: matchResult?.matchedName,
                            ),
                          if (isFavoriteTag) ...[
                            if (isFavoriteArtist) const SizedBox(height: 4),
                            FavoriteTagBadge(tagName: tagMatchResult.label),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _coverHeight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            comic.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: m.sectionTitle,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                              height: 1.3,
                            ),
                          ),
                          if (comic.primaryText.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              comic.primaryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: kCalmTextHeightBehavior,
                              strutStyle: calmStrut(m.label),
                              style: TextStyle(
                                fontSize: m.label,
                                fontWeight: FontWeight.w500,
                                color: c.accent,
                                height: 1.2,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                            ),
                          ],
                          if (comic.secondaryText.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              comic.secondaryText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: m.label,
                                color: c.text2,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (comic.updatedAtText.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              t.comicEntry.updatedAt(time: comic.updatedAtText),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: kCalmTextHeightBehavior,
                              strutStyle: calmStrut(m.micro),
                              style: TextStyle(
                                fontSize: m.micro,
                                color: c.text3,
                                height: 1.2,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          CalmBadge(
                            label: comic.finished
                                ? t.comicEntry.finished
                                : t.comicEntry.ongoing,
                            dot: true,
                            tone: comic.finished
                                ? CalmBadgeTone.success
                                : CalmBadgeTone.tonal,
                          ),
                          if (statText.isNotEmpty)
                            Text(
                              statText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: kCalmTextHeightBehavior,
                              strutStyle: calmStrut(m.micro),
                              style: TextStyle(
                                fontSize: m.micro,
                                color: c.text3,
                                height: 1.2,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildStatText() {
    final stats = <String>[];
    if (comic.likesCount > 0) {
      stats.add(t.comicEntry.likes(count: comic.likesCount));
    }
    if (comic.viewsCount > 0) {
      stats.add(t.comicEntry.views(count: comic.viewsCount));
    }
    return stats.join('  ');
  }

  Future<void> _showDeleteDialog(BuildContext context) async {
    final (title, content) = _dialogContent();
    if (title.isEmpty) {
      return;
    }

    await showPopupPanel(
      context: context,
      presentation: PopupPresentation.modal,
      builder: (dialogContext) => PopupPanel(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => dialogContext.pop(),
            child: Text(t.common.cancel),
          ),
          TextButton(
            onPressed: () async {
              dialogContext.pop();
              await _handleDelete();
            },
            child: Text(t.common.ok),
          ),
        ],
      ),
    );
  }

  (String, String) _dialogContent() {
    return switch (type) {
      ComicEntryType.favorite => (
        t.comicEntry.deleteFavorite,
        t.comicEntry.deleteFavoriteConfirm(title: comic.title),
      ),
      ComicEntryType.history => (
        t.comicEntry.deleteHistory,
        t.comicEntry.deleteHistoryConfirm(title: comic.title),
      ),
      ComicEntryType.download => (
        t.comicEntry.deleteDownload,
        t.comicEntry.deleteDownloadConfirm(title: comic.title),
      ),
      _ => ('', ''),
    };
  }

  Future<void> _handleDelete() async {
    try {
      if (type == ComicEntryType.favorite) {
        await _deleteFavorite();
      } else if (type == ComicEntryType.history) {
        await _deleteHistory();
      } else if (type == ComicEntryType.download) {
        await _deleteDownload();
      }
      refresh?.call();
    } catch (e, s) {
      logger.e('删除失败', error: e, stackTrace: s);
      showErrorToast(t.comicEntry.deleteFailed);
    }
  }

  Future<void> _deleteFavorite() async {
    final uniqueKey = '${comic.from.trim()}:${comic.id}';
    await database.favorites.markDeletedByKey(uniqueKey);
  }

  Future<void> _deleteHistory() async {
    final uniqueKey = '${comic.from.trim()}:${comic.id}';
    await database.histories.markDeletedByKey(uniqueKey);
  }

  Future<void> _deleteDownload() async {
    final uniqueKey = '${comic.from.trim()}:${comic.id}';
    final temp = await database.downloads.getByKey(uniqueKey);

    if (temp != null) {
      await database.downloads.removeById(temp.id);
    }

    await _deleteDownloadDirectory();
  }

  Future<void> _deleteDownloadDirectory() async {
    await deleteComicDownloadDirectory(comic.from, comic.id);
  }
}
