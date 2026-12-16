import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search/widget/search_bar.dart'
    show showPluginAdvancedSearchDialog;
import 'package:venire_design_system/venire_design_system.dart';

/// `blocState.pluginExtern = parsed.extern` 会把分页游标回填进
/// `SearchStates.pluginExtern`；订阅快照必须始终取「干净输入」。
void main() {
  test('withSearchInputExtern 只在未记录时初始化一次', () {
    final entry = SearchStates.initial().copyWith(
      from: 'bika',
      searchKeyword: 'k',
      pluginExtern: const {'sort': 'new'},
    );
    expect(entry.inputPluginExtern, isNull);

    final normalized = withSearchInputExtern(entry);
    expect(normalized.inputPluginExtern, {'sort': 'new'});

    // 幂等：已记录时原样返回，不会用被回填的 extern 覆盖。
    final polluted = normalized.copyWith(
      pluginExtern: const {'sort': 'new', 'nextUrl': 'https://x?page=2'},
    );
    final again = withSearchInputExtern(polluted);
    expect(again.inputPluginExtern, {'sort': 'new'});
    expect(identical(again, polluted), isTrue);
  });

  test('searchInputExtern 忽略响应回填的分页游标', () {
    final states = withSearchInputExtern(
      SearchStates.initial().copyWith(
        from: 'bika',
        searchKeyword: 'k',
        pluginExtern: const {'sort': 'new'},
      ),
    );

    // 首轮搜索成功后 bloc 用 parsed.extern 覆盖 pluginExtern。
    final afterSuccess = states.copyWith(
      pluginExtern: const {
        'sort': 'new',
        'nextUrl': 'https://example.com/?page=2',
        'prevUrl': 'https://example.com/?page=0',
        'currentUrl': 'https://example.com/?page=1',
      },
    );

    expect(searchInputExtern(afterSuccess), {'sort': 'new'});
    expect(searchInputExtern(afterSuccess).containsKey('nextUrl'), isFalse);
  });

  test('订阅 uniqueKey 不受分页游标影响，翻页后仍是同一份订阅', () {
    final entry = withSearchInputExtern(
      SearchStates.initial().copyWith(
        from: 'bika',
        searchKeyword: 'k',
        pluginExtern: const {'sort': 'new'},
      ),
    );
    final pageTwo = entry.copyWith(
      pluginExtern: const {
        'sort': 'new',
        'nextUrl': 'https://example.com/?page=2',
      },
    );

    final entryKey = searchSubscriptionUniqueKey(
      'bika',
      'k',
      searchInputExtern(entry),
    );
    final pageTwoKey = searchSubscriptionUniqueKey(
      'bika',
      'k',
      searchInputExtern(pageTwo),
    );
    expect(pageTwoKey, entryKey);
    // 直接拿被污染的 extern 会算出另一个键——这正是要避免的坑。
    expect(
      searchSubscriptionUniqueKey('bika', 'k', pageTwo.pluginExtern),
      isNot(entryKey),
    );
  });

  test('高级搜索应用后以干净输入为基，不把旧游标带进新任务', () {
    final polluted =
        withSearchInputExtern(
          SearchStates.initial().copyWith(
            from: 'bika',
            searchKeyword: 'k',
            pluginExtern: const {'sort': 'new'},
          ),
        ).copyWith(
          pluginExtern: const {
            'sort': 'new',
            'nextUrl': 'https://example.com/?page=2',
          },
        );

    // 模拟 showPluginAdvancedSearchDialog：以干净输入为基 + 新选择。
    final appliedExtern = <String, dynamic>{
      ...searchInputExtern(polluted),
      'sort': 'newest',
    };
    final applied = polluted
        .copyWith(pluginExtern: appliedExtern)
        .copyWith(inputPluginExtern: Map<String, dynamic>.from(appliedExtern));

    expect(applied.pluginExtern, {'sort': 'newest'});
    expect(searchInputExtern(applied), {'sort': 'newest'});
    expect(applied.pluginExtern.containsKey('nextUrl'), isFalse);
  });

  test('空关键词也能订阅：只有筛选参数时键同样稳定', () {
    final entry = withSearchInputExtern(
      SearchStates.initial().copyWith(
        from: 'bika',
        pluginExtern: const {
          'tags': ['a', 'b'],
        },
      ),
    );
    expect(searchInputExtern(entry), {
      'tags': ['a', 'b'],
    });
    expect(
      searchSubscriptionUniqueKey('bika', '', searchInputExtern(entry)),
      isNotEmpty,
    );
  });

  testWidgets('showPluginAdvancedSearchDialog 真实弹窗基于干净输入，丢弃响应游标', (
    tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pump();

    final polluted =
        withSearchInputExtern(
          SearchStates.initial().copyWith(
            from: 'bika',
            searchKeyword: 'k',
            pluginExtern: const {'sort': 'old'},
          ),
        ).copyWith(
          pluginExtern: const {
            'sort': 'old',
            'nextUrl': 'https://example.com/?page=2',
          },
        );

    SearchStates? result;
    unawaited(
      showPluginAdvancedSearchDialog(
        hostContext,
        initialState: polluted,
        fields: const [
          {
            'key': 'sort',
            'kind': 'choice',
            'label': '排序',
            'options': [
              {'value': 'old', 'label': '旧到新'},
              {'value': 'newest', 'label': '新到旧'},
            ],
          },
        ],
        values: const {'sort': 'newest'},
      ).then((value) => result = value),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.pluginExtern, {'sort': 'newest'});
    expect(result!.inputPluginExtern, {'sort': 'newest'});
    expect(result!.pluginExtern.containsKey('nextUrl'), isFalse);
  });
}
