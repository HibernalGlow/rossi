import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/bookshelf/bookshelf_setting_page.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

void main() {
  testWidgets('书架设置页可以切换封面大小', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final cubit = _TestGlobalSettingCubit();

    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: const MaterialApp(home: BookshelfSettingPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.bookshelfCoverSize), findsOneWidget);
    expect(find.text(t.settings.bookshelfCoverSizeStandard), findsOneWidget);

    await tester.tap(find.text(t.settings.bookshelfCoverSizeStandard));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.bookshelfCoverSizeCompact).last);
    await tester.pumpAndSettle();

    expect(cubit.state.bookshelfSetting.coverSize, BookshelfCoverSize.compact);
    expect(find.text(t.settings.bookshelfCoverSizeCompact), findsOneWidget);
  });
}
