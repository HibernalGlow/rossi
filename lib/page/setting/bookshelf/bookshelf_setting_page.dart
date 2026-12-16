import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/toast.dart';

@RoutePage()
class BookshelfSettingPage extends ConsumerStatefulWidget {
  const BookshelfSettingPage({super.key});

  @override
  ConsumerState<BookshelfSettingPage> createState() =>
      _BookshelfSettingPageState();
}

class _BookshelfSettingPageState extends ConsumerState<BookshelfSettingPage> {
  late final List<String> _homePageLabels = [
    t.bookshelf.favorite,
    t.bookshelf.history,
    t.bookshelf.download,
  ];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      globalSettingNotifierProvider.select(
        (current) => current.bookshelfSetting,
      ),
    );
    final notifier = ref.read(globalSettingNotifierProvider.notifier);

    return SettingPageShell(
      title: t.settings.bookshelf,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          settingSectionTitle(
            context,
            t.settings.bookshelf,
            icon: Icons.collections_bookmark_outlined,
          ),
          settingCardGroup([
            _homePageTile(state, notifier),
            _rememberSortTile(
              icon: Icons.favorite_outline,
              title: t.settings.bookshelfRememberFavoriteSort,
              subtitle: t.settings.bookshelfRememberFavoriteSortSubtitle,
              value: state.rememberFavoriteSort,
              onChanged: (value) => notifier.updateBookshelfSetting(
                (current) => current.copyWith(rememberFavoriteSort: value),
              ),
            ),
            _rememberSortTile(
              icon: Icons.history_outlined,
              title: t.settings.bookshelfRememberHistorySort,
              subtitle: t.settings.bookshelfRememberHistorySortSubtitle,
              value: state.rememberHistorySort,
              onChanged: (value) => notifier.updateBookshelfSetting(
                (current) => current.copyWith(rememberHistorySort: value),
              ),
            ),
            _rememberSortTile(
              icon: Icons.download_outlined,
              title: t.settings.bookshelfRememberDownloadSort,
              subtitle: t.settings.bookshelfRememberDownloadSortSubtitle,
              value: state.rememberDownloadSort,
              onChanged: (value) => notifier.updateBookshelfSetting(
                (current) => current.copyWith(rememberDownloadSort: value),
              ),
            ),
          ]),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _homePageTile(
    BookshelfSettingState state,
    GlobalSettingNotifier notifier,
  ) {
    final index = state.homePageIndex.clamp(0, _homePageLabels.length - 1);
    final items = {
      for (var i = 0; i < _homePageLabels.length; i++) i: _homePageLabels[i],
    };

    return CalmListTile(
      leading: settingTileIcon(Icons.home_outlined),
      title: t.settings.bookshelfHomePage,
      subtitle: t.settings.bookshelfHomePageSubtitle,
      trailing: FluentDropdown<int>(
        value: index,
        displayValue: _homePageLabels[index],
        items: items,
        onChanged: (int value) {
          if (value == index) return;
          notifier.updateBookshelfSetting(
            (current) => current.copyWith(homePageIndex: value),
          );
          showSuccessToast(t.common.settingSaved);
        },
      ),
    );
  }

  Widget _rememberSortTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return settingSwitchTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: (bool newValue) {
        onChanged(newValue);
        showSuccessToast(t.common.settingSaved);
      },
    );
  }
}
