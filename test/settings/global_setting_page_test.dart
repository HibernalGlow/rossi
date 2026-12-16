import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_browser.dart';
import 'package:zephyr/page/setting/global/global_setting.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

void main() {
  testWidgets('全局设置页按功能正确分组且分组标题不与条目重名', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final cubit = _TestGlobalSettingCubit();

    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: const MaterialApp(home: GlobalSettingPage()),
      ),
    );
    await tester.pumpAndSettle();

    final browser = tester.widget<SettingBrowser>(find.byType(SettingBrowser));
    final byTitle = {
      for (final group in browser.groups)
        group.title: group.entries.map((entry) => entry.title).toList(),
    };

    expect(
      byTitle.keys,
      containsAll([
        t.settings.personalizationGroup,
        t.settings.readingGroup,
        t.settings.libraryGroup,
        t.settings.applicationGroup,
      ]),
    );

    expect(
      byTitle[t.settings.personalizationGroup],
      contains(t.settings.appearance),
    );
    expect(
      byTitle[t.settings.readingGroup],
      containsAll([t.reader.settings, t.settings.eink]),
    );
    expect(
      byTitle[t.settings.libraryGroup],
      containsAll([
        t.settings.bookshelf,
        t.settings.storage,
        t.more.sync,
        t.settings.dataBackup,
      ]),
    );
    expect(
      byTitle[t.settings.applicationGroup],
      containsAll([
        t.settings.contentAndNetwork,
        t.settings.appBehavior,
        t.settings.debug,
        t.about.title,
      ]),
    );

    // 组标题不能和该组内的任何一个条目标题重名
    for (final group in browser.groups) {
      expect(group.entries.map((e) => e.title), isNot(contains(group.title)));
    }
  });
}
