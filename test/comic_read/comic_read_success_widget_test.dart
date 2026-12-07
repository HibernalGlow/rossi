import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/widgets/success/comic_read_success_widget.dart';
import 'package:zephyr/type/enum.dart';

Widget _emptyBuilder(BuildContext _) => const SizedBox.shrink();

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ImageSizeCubit 首次在 LayoutBuilder/BlocSelector 中懒加载时不触发 Provider 断言', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final settings = GlobalSettingCubit();
    final preferences = ComicReadPreferenceCubit();
    final reader = ReaderCubit();
    final seamless = ReaderSeamlessCubit(
      comicId: 'test-comic',
      from: 'pixiv',
      type: ComicEntryType.normal,
      comicInfo: null,
      initialOrder: 1,
    );
    final mediaSize = ValueNotifier<Size>(const Size(720, 1280));
    addTearDown(() async {
      mediaSize.dispose();
      await settings.close();
      await preferences.close();
      await reader.close();
      await seamless.close();
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: preferences),
          BlocProvider.value(value: reader),
          BlocProvider.value(value: seamless),
        ],
        child: ValueListenableBuilder<Size>(
          valueListenable: mediaSize,
          builder: (context, size, child) => MaterialApp(
            theme: ThemeData(useMaterial3: true),
            builder: (context, appChild) => MediaQuery(
              data: MediaQuery.of(context).copyWith(size: size),
              child: appChild!,
            ),
            home: child!,
          ),
          child: Scaffold(
            body: ComicReadSuccessWidget(
              comicId: 'test-comic',
              from: 'pixiv',
              epInfo: NormalComicEpInfo(
                length: 2,
                epId: 'ep-1',
                epName: 'ch1',
                docs: const [],
              ),
              chapterOrder: 1,
              buildInteractiveViewer: (_) => LayoutBuilder(
                builder: (context, constraints) =>
                    BlocSelector<ImageSizeCubit, ImageSizeState, double>(
                      selector: (state) => state.defaultWidth,
                      builder: (context, defaultWidth) => Text(
                        'defaultWidth:$defaultWidth',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
              ),
              buildPageCount: _emptyBuilder,
              buildProgressBar: _emptyBuilder,
              buildAppBar: _emptyBuilder,
              buildBottom: _emptyBuilder,
              buildAutoReadControl: _emptyBuilder,
              buildEinkControl: _emptyBuilder,
              buildSlideshowControl: _emptyBuilder,
              buildMagnifierLayer: _emptyBuilder,
              onReady: (_, _, _) {},
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final widthFinder = find.text('defaultWidth:720.0');
    expect(widthFinder, findsOneWidget);

    final cubitBefore = tester.element(widthFinder).read<ImageSizeCubit>();

    // 修改上层 MediaQuery 宽度，确认不会在 create/build 期间抛出异常且沿用同一 cubit 实例。
    mediaSize.value = const Size(960, 1280);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('defaultWidth:720.0'), findsOneWidget);
    final cubitAfter = tester.element(widthFinder).read<ImageSizeCubit>();
    expect(identical(cubitBefore, cubitAfter), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
