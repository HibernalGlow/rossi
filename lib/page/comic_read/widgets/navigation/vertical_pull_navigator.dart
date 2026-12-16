import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/util/context/context_extensions.dart';

class VerticalPullNavigator extends ConsumerWidget {
  final bool havePrev;
  final bool haveNext;
  final Future<void> Function() onPrev;
  final Future<void> Function() onNext;
  final Widget Function(BuildContext context, ScrollPhysics physics) builder;

  const VerticalPullNavigator({
    super.key,
    required this.havePrev,
    required this.haveNext,
    required this.onPrev,
    required this.onNext,
    required this.builder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const offset = 8;
    final triggerOffset = context.screenHeight / offset;
    final brightness = Theme.of(context).brightness;
    final readSetting = ref.watchEffectiveReadSetting();
    final foregroundColor = readSetting.resolveReaderForegroundColor(
      brightness,
    );
    final textStyle = TextStyle(color: foregroundColor);
    final iconTheme = IconThemeData(color: foregroundColor);

    final activeHeader = ClassicHeader(
      dragText: t.reader.pullDownToPrevChapter,
      armedText: t.reader.releaseToJumpPrevChapter,
      readyText: t.reader.releaseToLoadPrevChapter,
      processingText: t.common.loading,
      processedText: '',
      showText: true,
      showMessage: false,
      iconDimension: 16,
      spacing: 16,
      iconTheme: iconTheme,
      processedDuration: Duration.zero,
      textStyle: textStyle,
      triggerOffset: triggerOffset,
    );

    final activeFooter = ClassicFooter(
      dragText: t.reader.pullUpToNextChapter,
      armedText: t.reader.releaseToJumpNextChapter,
      readyText: t.reader.releaseToLoadNextChapter,
      processingText: t.common.loading,
      processedText: '',
      showText: true,
      showMessage: false,
      iconDimension: 16,
      spacing: 16,
      iconTheme: iconTheme,
      processedDuration: Duration.zero,
      infiniteOffset: null,
      textStyle: textStyle,
      triggerOffset: triggerOffset,
    );

    return EasyRefresh.builder(
      header: activeHeader,
      footer: activeFooter,
      triggerAxis: Axis.vertical,

      onRefresh: havePrev ? onPrev : null,
      onLoad: haveNext ? onNext : null,

      // 保持与 ClassicHeader/ClassicFooter 一致的 IndicatorPosition.above：
      // 若设为 locator/custom，当 havePrev 与 haveNext 同时变为 false 时，
      // EasyRefresh 会从 ClipPath(Stack) 退化为直接返回子组件，导致列表被卸载重挂载并重置滚动到 0。
      notRefreshHeader: const NotRefreshHeader(
        clamping: false,
        hitOver: true,
        position: IndicatorPosition.above,
      ),
      notLoadFooter: const NotLoadFooter(
        clamping: false,
        hitOver: true,
        position: IndicatorPosition.above,
      ),

      // 将 physics 传递给外部提供的子组件构建器
      childBuilder: (context, physics) {
        return builder(context, physics);
      },
    );
  }
}
