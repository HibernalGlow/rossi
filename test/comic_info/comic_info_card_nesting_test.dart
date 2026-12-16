import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/widgets/comic_operation.dart';
import 'package:zephyr/page/comic_info/widgets/creator_info.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/creator_link_card.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  testWidgets('CreatorInfoWidget 不存在 CalmCard 嵌套，且左侧零外边距对齐', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(
          brightness: Brightness.light,
          layoutMode: CalmLayoutMode.desktop,
        ),
        home: const Scaffold(
          body: CreatorInfoWidget(
            creator: Creator(
              id: 'u1',
              name: '测试作者',
              avatar: ComicImage(id: '', url: '', name: ''),
            ),
            from: 'src',
            imageKey: 'c1',
          ),
        ),
      ),
    );

    final linkCard = tester.widget<CreatorLinkCard>(
      find.byType(CreatorLinkCard),
    );
    expect(linkCard.padding, EdgeInsets.zero);
    expect(find.byType(CalmCard), findsNothing);
    expect(find.text('测试作者'), findsOneWidget);
  });

  testWidgets('ComicOperationWidget 桌面内联模式左对齐且无多余卡片嵌套', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    resetGlobalSettingForTest();

    final info = NormalComicAllInfo(
      comicInfo: const ComicInfo(
        id: 'c1',
        title: '测试漫画',
        titleMeta: [],
        description: '',
        cover: ComicImage(id: '', url: '', name: ''),
        metadata: [],
      ),
      eps: const [],
      recommend: const [],
      totalLikes: 12,
      totalComments: 5,
      allowLike: true,
      allowComments: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.desktop,
          ),
          home: Scaffold(
            body: SizedBox(
              width: 900,
              child: ComicOperationWidget(
                normalInfo: info,
                from: 'src',
                comicInfo: const <String, dynamic>{},
                initialCollected: false,
                inline: true,
              ),
            ),
          ),
        ),
      ),
    );

    final wrap = tester.widget<Wrap>(find.byType(Wrap));
    expect(wrap.alignment, WrapAlignment.start);
    expect(find.byType(CalmCard), findsNothing);
    expect(find.text(t.comicInfo.likes(count: 12)), findsOneWidget);
    expect(find.text(t.comicInfo.comments(count: 5)), findsOneWidget);
    expect(find.text(t.comicInfo.collect), findsOneWidget);
    expect(find.text(t.comicInfo.cloudCollect), findsOneWidget);
  });
}
