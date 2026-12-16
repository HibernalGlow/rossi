import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/provider/favorite_keys_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

/// 封面左上角的本地收藏标记。
///
/// 只订阅全局收藏键集合与「封面收藏标记」开关；任一不满足时返回空。
/// 没有 `ProviderScope` 的预览/测试环境直接隐藏，避免底层卡片强依赖全局容器。
class ComicFavoriteBadge extends StatelessWidget {
  const ComicFavoriteBadge({
    super.key,
    required this.from,
    required this.comicId,
    this.visible = true,
  });

  final String from;
  final String comicId;
  final bool visible;

  bool _hasProviderScope(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return true;
    } on StateError {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = from.trim();
    if (!visible || source.isEmpty || comicId.isEmpty) {
      return const SizedBox.shrink();
    }

    if (!_hasProviderScope(context)) {
      return const SizedBox.shrink();
    }

    final key = comicFavoriteKey(source, comicId);
    return Consumer(
      builder: (context, ref, _) {
        final isFavorite = ref.watch(
          favoriteKeysProvider.select(
            (keys) => keys.value?.contains(key) ?? false,
          ),
        );
        final showBadge = ref.watch(
          globalSettingNotifierProvider.select(
            (state) => state.bookshelfSetting.showFavoriteBadge,
          ),
        );
        if (!isFavorite || !showBadge) {
          return const SizedBox.shrink();
        }
        final c = context.calm;
        final m = context.calmMetrics;
        final size = m.isMobile ? 24.0 : 22.0;
        return IgnorePointer(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: c.surface.withValues(alpha: 0.92),
              shape: BoxShape.circle,
              border: Border.all(color: c.border, width: 1),
              boxShadow: c.shadowSm,
            ),
            child: Icon(
              Icons.star_rounded,
              size: size * 0.62,
              color: c.warning,
            ),
          ),
        );
      },
    );
  }
}
