import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/reader/embedded_rossi_translation_scope.dart';

void main() {
  testWidgets(
    'embedded translation scope coexists with the host TranslationProvider',
    (tester) async {
      // 模拟统一壳：Rossi 工作区的 TranslationProvider 常驻，Ptilo 内嵌的
      // 阅读器 / 阅读设置同时挂载。两者都在同一棵元素树里，嵌入式作用域必须
      // 不能再注册第二个 GlobalKey，否则 debug 会逐帧抛 duplicate GlobalKey。
      await tester.pumpWidget(
        TranslationProvider(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                Builder(
                  builder: (context) =>
                      Text('host:${context.t.reader.settings}'),
                ),
                EmbeddedRossiTranslationScope(
                  child: Builder(
                    builder: (context) =>
                        Text('embedded:${context.t.reader.settings}'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('host:${t.reader.settings}'), findsOneWidget);
      expect(find.text('embedded:${t.reader.settings}'), findsOneWidget);
    },
  );
}
