import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as material_ui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/embedded_reader_settings_panel.dart';

class _RossiSettings extends GlobalSettingCubit {
  _RossiSettings() {
    emit(state.copyWith(readSetting: state.readSetting.copyWith(readMode: 1)));
  }

  @override
  Future<void> copyReaderSettingsFrom(GlobalSettingCubit source) async {
    emit(
      state.copyWith(
        readSetting: source.state.readSetting,
        operationBindingSetting: source.state.operationBindingSetting,
      ),
    );
  }
}

void main() {
  testWidgets('Ptilo edits only its profile and confirms import and export', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final rossi = _RossiSettings();
    final profile = (await tester.runAsync(
      () => EmbeddedReaderSettingsCubit.openForPtilo(rossi),
    ))!;
    final labels = t.embeddedReader;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BlocProvider<GlobalSettingCubit>.value(
                value: profile,
                child: const EmbeddedReaderSettingsPanel(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(labels.rightToLeft));
    await tester.pumpAndSettle();
    expect(profile.state.readSetting.readMode, 2);
    expect(rossi.state.readSetting.readMode, 1);

    await tester.tap(find.text(labels.exportToRossi));
    await tester.pumpAndSettle();
    expect(find.text(labels.confirmExport), findsOneWidget);
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(rossi.state.readSetting.readMode, 1);
    await tester.tap(find.text(labels.exportToRossi));
    await tester.pumpAndSettle();
    await tester.tap(find.text(labels.replace));
    await tester.pumpAndSettle();
    expect(rossi.state.readSetting.readMode, 2);

    await tester.tap(find.text(labels.webtoon));
    await tester.pumpAndSettle();
    expect(profile.state.readSetting.readMode, 0);
    await tester.tap(find.text(labels.importFromRossi));
    await tester.pumpAndSettle();
    expect(find.text(labels.confirmImport), findsOneWidget);
    await tester.tap(find.text(labels.replace));
    await tester.pumpAndSettle();
    expect(profile.state.readSetting.readMode, 2);
    expect(rossi.state.readSetting.readMode, 2);
    expect(find.text(labels.transferSaved), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(profile.close());
    unawaited(rossi.close());
    await tester.pump();
  });

  testWidgets('full settings keep the caller profile above a Rossi navigator', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final rossi = _RossiSettings();
    final profile = (await tester.runAsync(
      () => EmbeddedReaderSettingsCubit.openForPtilo(rossi),
    ))!;
    tester.view.physicalSize = const Size(1000, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<GlobalSettingCubit>.value(value: rossi),
            BlocProvider(create: (_) => ComicReadPreferenceCubit()),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              material_ui.DefaultMaterialLocalizations.delegate,
            ],
            home: Scaffold(
              body: SingleChildScrollView(
                child: BlocProvider<GlobalSettingCubit>.value(
                  value: profile,
                  child: const EmbeddedReaderSettingsPanel(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final button = find.byKey(
      const ValueKey('rossi_embedded_open_full_reader_settings'),
    );
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('reader-settings-panel'));
    expect(sheet, findsOneWidget);
    expect(tester.element(sheet).read<GlobalSettingCubit>(), same(profile));
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(profile.close());
    unawaited(rossi.close());
    await tester.pump();
  });
}
