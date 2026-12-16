import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart' as flutter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/plugin_store/cubit/plugin_store_cubit.dart';
import 'package:zephyr/page/plugin_store/models/cloud_plugin_item.dart';
import 'package:zephyr/page/plugin_store/view/plugin_store_page.dart';
import 'package:zephyr/page/plugin_store/widgets/cloud_plugin_card.dart';

class _StoreCubit extends PluginStoreCubit {
  _StoreCubit() {
    emit(
      PluginStoreState(
        cloudPlugins: [
          for (var i = 0; i < 12; i++)
            CloudPluginItem.fromJson({'repo': 'owner/plugin-$i'}),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('插件商店列表延伸到屏幕底边，末项停在安全区上方', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: [
            flutter.DefaultMaterialLocalizations.delegate,
          ],
          home: BlocProvider<PluginStoreCubit>(
            create: (_) => _StoreCubit(),
            child: const PluginStorePageContent(),
          ),
        ),
      ),
    );

    final list = find.byType(ListView);
    expect(tester.getRect(list).bottom, 844);
    expect(tester.getRect(list).top, greaterThan(47));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(
      tester.getRect(find.byType(CloudPluginCard).last).bottom,
      lessThanOrEqualTo(844 - 34),
    );
  });
}
