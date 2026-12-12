/// 设置页的**冒烟**验证：只验「能建起来、并且如实反映存储里的状态」。
///
/// 为什么要这条：页面的 `_load` 用 `Future.wait` 收五种不同类型的返回值再逐个 `as` 转型，
/// `dart analyze` 对这种转型一律照绿，只有真跑一次才知道拿错下标会不会当场炸。
library;

import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart'
    show M3ESwitch;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/ocr/ocr_setting_page.dart';
import 'package:zephyr/reader/page_display_source.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/app_identity/freya_secrets.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/translated_page_display_mode.dart';
import 'package:zephyr/src/rust/frb_generated.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  /// 原生库要在 **FakeAsync 区之外**初始化一次：`testWidgets` 体里 await 一个真异步
  /// （`RustLib.init` 要 dlopen + 起线程）永远不会推进，只会等到 10 min 超时。
  /// 这条测试要问 Rust 侧要「本机各段落点」，而设置页拿不到时会安静地不画那一行
  /// （宁可不说，也不替构建撒谎），所以必须先确认原生库真的在 ——
  /// 否则那条「找不到文案」的断言会误报成页面错。
  var nativeReady = false;
  var nativeError = '';

  setUpAll(() async {
    try {
      final dylib = Platform.environment['ROSSI_OCR_SETTINGS_DYLIB'];
      await RustLib.init(
        externalLibrary: dylib == null ? null : ExternalLibrary.open(dylib),
      );
      nativeReady = true;
    } catch (e) {
      nativeError = '$e';
    }
  });

  setUp(() async {
    root = await Directory.systemTemp.createTemp('rossi_ocr_page_test_');
    setFreyaSnapshotForTest(
      FreyaStorageSnapshot.fromJson({
        'status': 'active',
        'project_root': root.path,
        'database_dir': root.path,
        'library_dir': root.path,
        'shared_models_dir': root.path,
        'config_dir': root.path,
        'cache_dir': root.path,
        'logs_dir': root.path,
      }),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, (call) async => root.path);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, null);
    FreyaSecrets.resetForTest();
    setFreyaSnapshotForTest(null);
    await root.delete(recursive: true);
  });

  Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('设置页 10 s 内未出现 $finder');
      }
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tester.pump();
  }

  /// 泵到页面真的加载完（权重那一段进树）为止。
  ///
  /// 不写死次数：`_load` 那几条是**真**文件 IO，全仓一起跑、机器被 e2e 占满时
  /// 固定 6 次泵会不够，于是偶尔看到的还是加载转圈。
  /// 第三条（API Key 掩码）尤其吃这个：它断言的是「不该出现」，
  /// 页面还在转圈时它一样会绿 —— 那是假绿，不是通过。
  Future<void> pump(WidgetTester tester) async {
    // 视口拉高：`ListView(children:)` 只建可见的那几行，默认 600 高的窗口里
    // 「模型权重」那段根本进不了树，`find` 会报「0 个」而不是「在屏幕外」。
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // 必须走 runAsync：页面的 `_load` 做的是**真**文件 IO（临时目录列表），
    // 而 pump/pumpAndSettle 跑在 FakeAsync 里不会推进真实事件循环 ——
    // 直接 pumpAndSettle 的结果是永远卡在加载转圈上（实测超时）。
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: const OcrSettingPage()));
      await pumpUntil(tester, find.text(t.ocr.modelSection));
    });
  }

  testWidgets('什么都没配：如实说还缺端点，并把 5 个权重全列为缺失', (tester) async {
    // 钉到端点档：macOS 的默认档是 Apple 端侧翻译（不要端点），
    // 不钉住的话这条在 Mac 上根本不会出现「还缺端点」这句。
    SharedPreferences.setMockInitialValues({
      'ocr_translate_engine': 'endpoint',
    });
    await pump(tester);
    expect(find.text(t.ocr.notConfigured), findsOneWidget);
    expect(find.textContaining(OcrModels.detFile), findsOneWidget);
    expect(find.textContaining(OcrModels.inpaintFile), findsOneWidget);
  });

  testWidgets('macOS 默认档是 Apple 端侧：不逼用户先填端点', (tester) async {
    SharedPreferences.setMockInitialValues({'ocr_translate_engine': 'apple'});
    await pump(tester);
    expect(
      find.text(t.ocr.notConfigured),
      findsNothing,
      reason: '端侧翻译不要端点也不要 key，别挂一句「还没配好」把人挡在门外',
    );
    // 权重那一段与引擎无关，该在的还得在。
    expect(find.textContaining(OcrModels.detFile), findsOneWidget);
  }, skip: !Platform.isMacOS);

  testWidgets('配好了：提示消失，存的值原样回填', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ocr_translate_engine': 'endpoint',
      'ocr_base_url': 'http://127.0.0.1:11434/v1',
      'ocr_model': 'qwen2.5:14b',
      'ocr_target_lang': 'en',
      'ocr_glossary': 'トカゲ=石龙子\n先生=老师',
    });
    await pump(tester);

    expect(find.text(t.ocr.notConfigured), findsNothing);
    expect(find.text('http://127.0.0.1:11434/v1'), findsOneWidget);
    expect(find.text('qwen2.5:14b'), findsOneWidget);
    expect(find.text('en'), findsOneWidget);
    // 术语表只铺第一条，多了省略：整段贴上去会把那行撑爆。
    expect(find.textContaining('トカゲ=石龙子'), findsOneWidget);
    expect(find.textContaining('先生=老师'), findsNothing);
  });

  testWidgets('API Key 在列表里是掩码，不裸奔', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ocr_translate_engine': 'endpoint',
      'ocr_base_url': 'https://x.example/v1',
      'ocr_model': 'm',
      'ocr_api_key': 'sk-super-secret',
    });
    await pump(tester);
    // 先要「那一行画出来了」，再判「没有明文」—— 只看后半句的话，
    // 页面卡在加载转圈上也会绿，那是假绿。
    expect(find.textContaining('••••••'), findsOneWidget);
    expect(find.textContaining('sk-super-secret'), findsNothing);
  });

  testWidgets('诊断那一节：有「翻译日志」入口（点开能看、能复制、能定位文件）', (tester) async {
    await pump(tester);
    expect(find.text(t.ocr.logSection), findsOneWidget);
    // 标题与按钮各一处 —— 只数「找得到」，别把「那一行根本没进树」读成通过。
    expect(find.text(t.ocr.viewLog), findsNWidgets(2));
    expect(find.text(t.ocr.logHint), findsOneWidget);
    await tester.tap(find.byType(TextButton).last);
    await tester.pump();
    expect(find.text(t.ocr.logDialogTitle), findsOneWidget);
    expect(
      find.text(t.ocr.logEmpty),
      findsOneWidget,
      reason: '还没跑过就该明说没有，而不是开一个空框',
    );
    expect(find.text(t.ocr.copyLog), findsOneWidget);
    expect(find.text(t.ocr.openLogLocation), findsOneWidget);
  });

  testWidgets('推理后端那行下面，如实说本机各段会落到哪条 EP', (tester) async {
    if (!nativeReady) {
      markTestSkipped('原生库加载不了（$nativeError）');
      return;
    }
    await pump(tester);
    // 值来自 Rust 侧同一把尺子（`ocr_core::stage_ep_plan`）：Windows 上 auto 落成
    // 检测 cpu / 识别 directml / 擦字 directml，其余平台三段都是 cpu。
    final expected = Platform.isWindows
        ? t.ocr.epPlan(
            detect: 'cpu',
            recognize: 'directml',
            inpaint: 'directml',
          )
        : t.ocr.epPlan(detect: 'cpu', recognize: 'cpu', inpaint: 'cpu');
    expect(
      find.text(expected),
      findsOneWidget,
      reason: '选了 auto 就得说清本机各段实际会落到哪条 —— 这正是「不静默退回 CPU」的一半',
    );
  });

  testWidgets('本地快速档默认关，从设置页可实际写入和关闭', (tester) async {
    await pump(tester);
    final title = find.text(t.ocr.compactLocalTranslation);
    final row = find.ancestor(of: title, matching: find.byType(ListTile));
    final toggle = find.descendant(of: row, matching: find.byType(M3ESwitch));
    expect(tester.widget<M3ESwitch>(toggle).value, isFalse);
    expect(
      find.text(
        t.ocr.compactLocalTranslationSubtitle(
          pixels: OcrSettings.compactLocalTranslationMaxSide,
        ),
      ),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      for (final value in [true, false]) {
        await tester.ensureVisible(title);
        await tester.tap(title);
        await pumpUntil(
          tester,
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (widget) => widget is M3ESwitch && widget.value == value,
            ),
          ),
        );
        expect(await OcrSettings.loadCompactLocalTranslation(), value);
        expect(tester.widget<M3ESwitch>(toggle).value, value);
      }
    });
  }, skip: !Platform.isMacOS && !Platform.isWindows);

  testWidgets(
    'HD relettering defaults on and can switch back to the legacy route',
    (tester) async {
      await pump(tester);
      final title = find.text(t.ocr.cleanBaseTranslationSr);
      expect(title, findsOneWidget);
      final row = find.ancestor(of: title, matching: find.byType(ListTile));
      final toggle = find.descendant(of: row, matching: find.byType(M3ESwitch));
      expect(await OcrSettings.loadCleanBaseTranslationSr(), isTrue);
      expect(tester.widget<M3ESwitch>(toggle).value, isTrue);
      await tester.runAsync(() async {
        for (final value in [false, true]) {
          await tester.ensureVisible(title);
          await tester.tap(title);
          await pumpUntil(
            tester,
            find.descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (widget) => widget is M3ESwitch && widget.value == value,
              ),
            ),
          );
          expect(await OcrSettings.loadCleanBaseTranslationSr(), value);
        }
      });
    },
    skip: !Platform.isMacOS && !Platform.isWindows,
  );

  testWidgets('显示方式：默认烘焙，且叠层那句说明不画', (tester) async {
    await pump(tester);
    expect(find.text(t.ocr.displaySection), findsOneWidget);
    expect(find.text(t.ocr.displayChoice), findsOneWidget);
    expect(find.text(t.ocr.displayBaked), findsOneWidget);
    // 反向着陆：叠层的说明只在选了那一档时出现。少了这条，「画了两档的说明」
    // 这种错也能绿 —— 而用户会以为已经在用叠层了。
    expect(find.text(t.ocr.displayOverlay), findsNothing);
    expect(find.text(t.ocr.displayOverlayHint), findsNothing);
  });

  testWidgets('显示方式：存的是叠层就照实回填，并说出它怎么和超分共处', (tester) async {
    SharedPreferences.setMockInitialValues({'ocr_display_choice': 'overlay'});
    await pump(tester);
    expect(find.text(t.ocr.displayOverlay), findsOneWidget);
    expect(find.text(t.ocr.displayBaked), findsNothing);
    expect(find.text(t.ocr.displayOverlayHint), findsOneWidget);
  });

  testWidgets('显示方式：点开换档，控制器读的那一份真的变了', (tester) async {
    await pump(tester);
    // 走**用户那条路**：点触发键开菜单、点另一档、等关闭动画把 onSelected 放出来。
    // 只断言「页面显示对了」不算 —— 存储没落地时界面照样是绿的。
    await tester.runAsync(() async {
      await tester.tap(find.text(t.ocr.displayBaked));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(t.ocr.displayOverlay));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    });

    expect(
      await TranslatedPageDisplayMode.load(),
      TranslatedPageDisplayChoice.overlay,
    );
    expect(find.text(t.ocr.displayOverlay), findsOneWidget);
    expect(find.text(t.ocr.displayOverlayHint), findsOneWidget);
  });

  testWidgets('识别器档位：存的是轻量 CTC 时只要求 CTC 权重，不再列 manga-ocr 编解码器', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ocr_recognizer_profile': OcrRecognizerProfile.ctcLight.id,
    });
    await pump(tester);
    expect(find.text('识别器档位'), findsOneWidget);
    expect(find.textContaining(OcrCtcModels.ctcRecFile), findsOneWidget);
    expect(find.textContaining(OcrCtcModels.ctcDictFile), findsOneWidget);
    expect(find.textContaining(OcrModels.encoderFile), findsNothing);
  });

  testWidgets('识别器档位：点开切到轻量 CTC，持久化与缺失权重列表同步更新', (tester) async {
    await pump(tester);
    final legacyLabel = OcrSettings.recognizerProfileChoices
        .firstWhere((c) => c.$1 == OcrRecognizerProfile.mangaOcrLegacy)
        .$2;
    final ctcLabel = OcrSettings.recognizerProfileChoices
        .firstWhere((c) => c.$1 == OcrRecognizerProfile.ctcLight)
        .$2;
    expect(find.text(legacyLabel), findsOneWidget);
    expect(find.textContaining(OcrModels.encoderFile), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text(legacyLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(ctcLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await pumpUntil(tester, find.textContaining(OcrCtcModels.ctcRecFile));
    });

    expect(
      await OcrSettings.loadRecognizerProfile(),
      OcrRecognizerProfile.ctcLight,
    );
    expect(find.text(ctcLabel), findsOneWidget);
    expect(find.textContaining(OcrCtcModels.ctcRecFile), findsOneWidget);
    expect(find.textContaining(OcrModels.encoderFile), findsNothing);
  });
}
