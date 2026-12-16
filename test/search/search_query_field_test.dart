import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search/widget/search_bar.dart' as search;
import 'package:zephyr/page/search/widget/search_input_dialog.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// SearchQueryField：多行展示 + 回车即搜。
///
/// 断言 `TextInputType.text + maxLines 6` 组合不被回退：
/// multiline 的 keyboardType 会让 Android IME 直接忽略
/// textInputAction.search（a45ae20 的教训），text 则下发
/// actionSearch，同时靠软换行撑高展示。
/// didChangeDependencies 对无 RouterScope 的裸 pump 做了容错，
/// 所以这里不需要搭整页路由，直接 pump 输入框即可。
void main() {
  for (final scale in [1.0, 2.5]) {
    testWidgets('手机结果栏在字号倍率 $scale 下保留完整的搜索点击区域', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.phone,
          ),
          home: Scaffold(
            appBar: AppBar(
              title: SearchQueryField(query: '搜索词', onTap: () => taps++),
            ),
          ),
        ),
      );

      final field = find.byType(SearchQueryField);
      final target = tester.getRect(field);
      final pill = tester.getRect(
        find.descendant(of: field, matching: find.byType(AnimatedContainer)),
      );
      final text = tester.getRect(find.text('搜索词'));
      expect(pill.center.dy, target.center.dy);
      expect(target.height, greaterThanOrEqualTo(48));
      if (scale == 1.0) {
        expect(pill.height, 40);
        expect(target.height, 48);
      }
      expect(text.top, greaterThanOrEqualTo(pill.top));
      expect(text.bottom, lessThanOrEqualTo(pill.bottom));
      await tester.tapAt(target.topCenter + const Offset(0, 1));
      await tester.tapAt(target.bottomCenter - const Offset(0, 1));
      expect(taps, 2);
      expect(tester.takeException(), isNull);
    });
  }

  for (final query in ['', '中文 abc', '一段会在窄屏搜索框里自动换行的中文搜索词']) {
    testWidgets(
      'tapping the search page keeps the first character in place ("$query")',
      (tester) async {
        tester.view.devicePixelRatio = 2.75;
        tester.view.physicalSize = const Size(1072, 2321);
        tester.platformDispatcher.textScaleFactorTestValue = 1.2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            theme: CalmTheme.build(brightness: Brightness.light),
            home: Scaffold(
              body: BlocProvider(
                create: (_) => SearchCubit(SearchStates(searchKeyword: query)),
                child: const Column(children: [search.SearchBar()]),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        final focus = tester.widget<TextField>(field).focusNode!;
        expect(focus.hasFocus, isTrue);
        await tester.tapAt(const Offset(20, 250));
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isFalse);

        Offset firstCharacter() {
          const first = TextSelection(baseOffset: 0, extentOffset: 1);
          if (query.isEmpty) {
            final hint = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: field,
                matching: find.text(t.search.searchHint),
              ),
            );
            return hint.localToGlobal(
              hint.getBoxesForSelection(first).first.toRect().topLeft,
            );
          }
          final text = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          return text.localToGlobal(
            text.getBoxesForSelection(first).first.toRect().topLeft,
          );
        }

        final origin = firstCharacter();
        final bounds = tester.getRect(field);
        await tester.tap(field);
        await tester.pump();
        for (var frame = 0; frame < 14; frame++) {
          if (frame == 4) {
            tester.view.viewInsets = const FakeViewPadding(bottom: 800);
          }
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            firstCharacter(),
            offsetMoreOrLessEquals(origin, epsilon: 0.01),
          );
          expect(tester.getRect(field), bounds);
        }
        expect(focus.hasFocus, isTrue);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  for (final query in ['', '中文 abc']) {
    testWidgets(
      'opening the editor preserves text position (query: "$query")',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        const hint = '搜索…';
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 260,
                  child: SearchQueryField(query: query, hintText: hint),
                ),
              ),
            ),
          ),
        );

        const firstCharacter = TextSelection(baseOffset: 0, extentOffset: 1);
        Offset firstGlyph(RenderParagraph text) => text.localToGlobal(
          text.getBoxesForSelection(firstCharacter).first.toRect().topLeft,
        );
        final label = find.text(query.isEmpty ? hint : query);
        final idleText = tester.renderObject<RenderParagraph>(label);
        final idleIcon = find.byIcon(Icons.search_rounded).first;
        await tester.tap(label);
        await tester.pumpAndSettle();

        void checkPosition() {
          final editor = find.byType(TextField);
          final editable = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          final activeOrigin = query.isEmpty
              ? firstGlyph(
                  tester.renderObject<RenderParagraph>(
                    find.descendant(of: editor, matching: find.text(hint)),
                  ),
                )
              : editable.localToGlobal(
                  editable
                      .getBoxesForSelection(firstCharacter)
                      .first
                      .toRect()
                      .topLeft,
                );
          expect(
            activeOrigin,
            offsetMoreOrLessEquals(firstGlyph(idleText), epsilon: 0.5),
          );
          expect(
            tester.getCenter(find.byIcon(Icons.search_rounded).last),
            tester.getCenter(idleIcon),
          );
        }

        checkPosition();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        checkPosition();
      },
    );
  }

  testWidgets('tapping the search field fades in the focused editor', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SearchQueryField(query: 'abc')),
      ),
    );
    await tester.tap(find.text('abc'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    final editor = find.byType(TextField);
    final fade = find
        .ancestor(of: editor, matching: find.byType(Opacity))
        .first;
    expect(tester.widget<Opacity>(fade).opacity, inExclusiveRange(0.0, 1.0));
    expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(fade).opacity, 1);
  });

  testWidgets('shows multiple lines and submits on search action', (
    tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());

    var submitted = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchQueryField(
            query: '',
            autoExpand: true,
            onSubmitted: (value) => submitted = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final textField = tester.widget<TextField>(find.byType(TextField));
    // multiline 会让 Android IME 忽略 search action，必须是 text。
    expect(textField.keyboardType, TextInputType.text);
    expect(textField.textInputAction, TextInputAction.search);
    // 单行是 a45ae20 的临时方案：只能显示一行。多行展示必须 maxLines > 1。
    expect(textField.maxLines, greaterThan(1));
    // 硬换行必须被拦截，否则粘贴带 \n 的词会真的换行而不是提交。
    expect(textField.inputFormatters, isNotNull);

    await tester.enterText(find.byType(TextField), 'abc\ndef');
    expect(find.text('abc\ndef'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(submitted, 'abcdef');
  });

  testWidgets('taps in text-field group do not dismiss overlay', (
    tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());

    // 同一页再放一个普通 TextField，保证点按它会把焦点抢走：
    // 这样能区分"同组点按不收"和"焦点丢失收"两种路径。
    final otherFocus = FocusNode();
    addTearDown(otherFocus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SearchQueryField(
                query: '',
                autoExpand: true,
                onSubmitted: (_) {},
              ),
              // 模拟系统选词菜单/粘贴手柄：框架把它们包在 groupId=EditableText
              // 的 TextFieldTapRegion 里（见 SDK text_selection.dart），
              // 同组点按必须视为 inside，不能触发浮层的 onTapOutside。
              const TextFieldTapRegion(
                // SizedBox 本身不参与 hitTest、点按会穿透到底层，
                // 用 ColoredBox 保证 tap 真落在同组区域内。
                child: ColoredBox(
                  key: Key('fake-toolbar'),
                  color: Color(0x00000000),
                  child: SizedBox(width: 100, height: 40),
                ),
              ),
              TextField(key: const Key('other-field'), focusNode: otherFocus),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 浮层展开：overlay 里的输入框 + 页面的普通输入框都在树上。
    expect(find.byType(TextField), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('fake-toolbar')));
    await tester.pump();

    // 同组点按：浮层不收，输入框还在。
    expect(find.byType(TextField), findsNWidgets(2));

    // 反例：点真正的外部（另一个普通 TextField），焦点被抢走，
    // _watchFocusLoss 生效，浮层才收起。
    await tester.tap(find.byKey(const Key('other-field')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
  testWidgets('dismisses overlay when focus moves to another page', (
    tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SearchQueryField(
                query: 'abc',
                autoExpand: true,
                onSubmitted: (_) {},
              ),
              const TextField(key: Key('other-page-field')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // autoExpand 已展开：书架浮层 + 另一个输入框都在树上。
    expect(find.byType(TextField), findsNWidgets(2));

    // 模拟 push 新路由后焦点被抢走：点新页输入框，书架浮层失焦即收起。
    await tester.tap(find.byKey(const Key('other-page-field')));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('hides overlay when tab becomes inactive', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());

    var tabActive = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, refresh) => Column(
              children: [
                // 桌面端 IndexedStack 切走：Visibility 翻转但 TickerMode 不变；
                // 移动端切走：Offstage + TickerMode(enabled:false)。
                // 这里用 Visibility 复刻桌面端路径。
                Visibility(
                  visible: tabActive,
                  maintainState: true,
                  child: SearchQueryField(
                    query: 'abc',
                    autoExpand: true,
                    onSubmitted: (_) {},
                  ),
                ),
                TextButton(
                  onPressed: () => refresh(() => tabActive = false),
                  child: const Text('switch tab'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // autoExpand 已展开：overlay 里有一个可聚焦的 TextField。
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.text('switch tab'));
    await tester.pumpAndSettle();

    // 浮层收起：TextField 随 overlay entry 一起移除。
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets(
    'desktop editInPlace field centers EditableText and hint vertically',
    (tester) async {
      await LocaleSettings.setLocale(AppLocale.zhCn);
      addTearDown(() => LocaleSettings.useDeviceLocale());

      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.desktop,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: SearchQueryField(
                  query: '',
                  autoExpand: true,
                  editInPlace: true,
                  hintText: '搜索...',
                  onSubmitted: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fieldRect = tester.getRect(find.byType(SearchQueryField));
      final textFieldFinder = find.byType(TextField);
      final textFieldRect = tester.getRect(textFieldFinder);
      final editableRect = tester.getRect(find.byType(EditableText));
      final hintFinder = find.descendant(
        of: textFieldFinder,
        matching: find.text('搜索...'),
      );
      final hintRect = tester.getRect(hintFinder);

      expect(textFieldRect.center.dy, closeTo(fieldRect.center.dy, 0.5));
      expect(editableRect.center.dy, closeTo(textFieldRect.center.dy, 0.5));
      expect(hintRect.center.dy, closeTo(textFieldRect.center.dy, 0.5));
      expect(tester.widget<TextField>(textFieldFinder).style?.letterSpacing, 0);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.macOS,
      TargetPlatform.linux,
    }),
  );
}
