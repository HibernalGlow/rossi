import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/provider/favorite_keys_provider.dart';
import 'package:zephyr/widgets/comic_simplify_entry/favorite_badge.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  testWidgets('收藏键存在时显示星标，移除后隐藏', (tester) async {
    final controller = StreamController<Set<String>>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteKeysProvider.overrideWith((ref) => controller.stream),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ComicFavoriteBadge(from: 'plugin-a', comicId: '1'),
          ),
        ),
      ),
    );

    controller.add(const <String>{});
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNothing);

    controller.add(const <String>{'plugin-a:1'});
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);

    controller.add(const <String>{});
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });

  testWidgets('关闭封面收藏标记后隐藏，打开后恢复', (tester) async {
    final settings = resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteKeysProvider.overrideWithValue(
            const AsyncValue.data(<String>{'plugin-a:1'}),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ComicFavoriteBadge(from: 'plugin-a', comicId: '1'),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.star_rounded), findsOneWidget);

    settings.updateBookshelfSetting(
      (current) => current.copyWith(showFavoriteBadge: false),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNothing);

    settings.updateBookshelfSetting(
      (current) => current.copyWith(showFavoriteBadge: true),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
  });

  testWidgets('source 或 comicId 为空时不显示', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteKeysProvider.overrideWithValue(
            const AsyncValue.data(<String>{':1'}),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ComicFavoriteBadge(from: ' ', comicId: '1'),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });

  testWidgets('没有 ProviderScope 时直接隐藏且不抛异常', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ComicFavoriteBadge(from: 'plugin-a', comicId: '1'),
        ),
      ),
    );

    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });
}
