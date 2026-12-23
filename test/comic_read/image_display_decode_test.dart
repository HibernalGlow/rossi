import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/image/image_display.dart';
import 'package:zephyr/provider/global_setting_provider.dart';

import '../support/global_setting_test_helper.dart';

/// 1x1 透明 PNG。
final Uint8List _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// 覆写内存里的阅读设置（没有数据库，不落盘）。
void setReadSetting(GlobalSettingStore store, ReadSettingState readSetting) {
  store.updateState((current) => current.copyWith(readSetting: readSetting));
}

Future<File> _createTempPngFile(WidgetTester tester) async {
  final tempDir = Directory.systemTemp.createTempSync('image_display_');
  addTearDown(() {
    try {
      tempDir.deleteSync(recursive: true);
    } on FileSystemException {
      // 图片异步读取可能仍持有句柄，临时目录交给系统清理。
    }
  });
  return File('${tempDir.path}/page.png')..writeAsBytesSync(_onePixelPng);
}

Future<void> _pumpImageDisplay(
  WidgetTester tester, {
  required File imageFile,
  required ReaderCubit readerCubit,
  double width = 400,
  bool isColumn = true,
  int pageSlotIndex = 0,
}) async {
  final sizeCubit = ImageSizeCubit.create(
    defaultWidth: width,
    count: 5,
    sourceTag: 'test',
    pageKeys: const ['page_0', 'page_1', 'page_2', 'page_3', 'page_4'],
    chapterOrder: 0,
    persistedCache: const {},
  );
  addTearDown(sizeCubit.close);

  await tester.pumpWidget(
    ProviderScope(
      child: MultiBlocProvider(
        providers: [
          BlocProvider<GlobalSettingCubit>.value(
            value: GlobalSettingStore.instance.cubit,
          ),
          BlocProvider(create: (_) => ComicReadPreferenceCubit()),
          BlocProvider<ReaderCubit>.value(value: readerCubit),
          BlocProvider<ImageSizeCubit>.value(value: sizeCubit),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: width,
              child: ImageDisplay(
                imagePath: imageFile.path,
                isColumn: isColumn,
                pageSlotIndex: pageSlotIndex,
                sizeCacheIndex: pageSlotIndex,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('高 DPI 下按屏幕物理像素解码（cacheWidth = 逻辑宽度 × dpr）', (tester) async {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);

    final imageFile = await _createTempPngFile(tester);
    resetGlobalSettingForTest();
    final readerCubit = ReaderCubit();
    addTearDown(readerCubit.close);

    await _pumpImageDisplay(
      tester,
      imageFile: imageFile,
      readerCubit: readerCubit,
    );

    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image;
    expect(provider, isA<ResizeImage>());
    // 逻辑宽度 400 × dpr 3；若直接传逻辑宽度，高 DPI 下会按 400 物理像素解码而发虚。
    expect((provider as ResizeImage).width, 1200);
    // 常规列模式未解析尺寸前也必须保持 BoxFit.contain，防止图片按 1:1.2 占位框被拉伸压扁。
    expect(image.fit, BoxFit.contain);
  });

  testWidgets('传入 paintSize 时常规页保持 BoxFit.contain，不因占位比例错配而拉伸', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('image_display_fit_');
    addTearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } on FileSystemException {
        // 临时目录交给系统清理。
      }
    });
    final imageFile = File('${tempDir.path}/page.png')
      ..writeAsBytesSync(_onePixelPng);

    final globalCubit = GlobalSettingCubit();
    final readerCubit = ReaderCubit();
    final sizeCubit = ImageSizeCubit.create(
      defaultWidth: 400,
      count: 1,
      sourceTag: 'pixiv',
      pageKeys: const ['page_0'],
      chapterOrder: 0,
      persistedCache: const {},
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: globalCubit),
          BlocProvider.value(value: ComicReadPreferenceCubit()),
          BlocProvider.value(value: readerCubit),
          BlocProvider.value(value: sizeCubit),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 480,
              child: ImageDisplay(
                imagePath: imageFile.path,
                isColumn: false,
                pageSlotIndex: 0,
                sizeCacheIndex: 0,
                paintSize: const Size(400, 480),
              ),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.contain);
  });

  testWidgets('智能高清模式：低分辨率屏平时按屏幕像素，放大后活跃页切换为原图并保持', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 480);
    addTearDown(tester.view.reset);

    final imageFile = await _createTempPngFile(tester);
    resetGlobalSettingForTest();
    final readerCubit = ReaderCubit();
    addTearDown(readerCubit.close);

    await _pumpImageDisplay(
      tester,
      imageFile: imageFile,
      readerCubit: readerCubit,
      width: 360,
      isColumn: false,
      pageSlotIndex: 0,
    );

    // 1. 未放大时使用屏幕物理像素宽度 360。
    var image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 360);

    // 2. 放大后活跃页切换为原图分辨率（不再包 ResizeImage）。
    readerCubit.updateIsZoomed(true);
    await tester.pump();

    image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<FileImage>());

    // 3. 缩回 1.0 后当前页仍保持原图，避免反复重解码和闪烁。
    readerCubit.updateIsZoomed(false);
    await tester.pump();

    image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<FileImage>());
  });

  testWidgets('智能高清模式：非活跃远端槽位放大时不提前触发原图解码', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 480);
    addTearDown(tester.view.reset);

    final imageFile = await _createTempPngFile(tester);
    resetGlobalSettingForTest();
    final readerCubit = ReaderCubit()..updateCurrentSlot(0);
    addTearDown(readerCubit.close);

    await _pumpImageDisplay(
      tester,
      imageFile: imageFile,
      readerCubit: readerCubit,
      width: 360,
      isColumn: true,
      pageSlotIndex: 3,
    );

    readerCubit.updateIsZoomed(true);
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 360);
  });

  testWidgets('屏幕像素模式：放大后仍保持 ResizeImage；原图模式：未放大也直接解码原图', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 480);
    addTearDown(tester.view.reset);

    final imageFile = await _createTempPngFile(tester);
    final globalStore = resetGlobalSettingForTest();
    setReadSetting(
      globalStore,
      const ReadSettingState(imageDecodeMode: ReaderImageDecodeMode.screenFit),
    );
    final readerCubit = ReaderCubit()..updateIsZoomed(true);
    addTearDown(readerCubit.close);

    await _pumpImageDisplay(
      tester,
      imageFile: imageFile,
      readerCubit: readerCubit,
      width: 360,
    );

    var image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 360);

    // 切换到原图分辨率模式，即使未放大也直接用原图。
    readerCubit.updateIsZoomed(false);
    setReadSetting(
      globalStore,
      const ReadSettingState(imageDecodeMode: ReaderImageDecodeMode.original),
    );
    await tester.pump();

    image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<FileImage>());
  });
}
