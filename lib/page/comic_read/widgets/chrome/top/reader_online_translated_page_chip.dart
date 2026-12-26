import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translate_detail_popover.dart';
import 'package:zephyr/reader/online_translated_page_surface.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_status.dart';
import 'package:zephyr/service/ocr/ocr_model_downloader.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/widgets/toast.dart';

/// 顶栏上给**在线图源**（Rossi 插件漫画 + Ptilo 外部画廊）用的「译文」单胶囊。
///
/// 对齐 `ReaderUpscaleStatusChip` 展开面板，支持分阶段预处理与整章预翻译控制。
class ReaderOnlineTranslatedPageChip extends StatelessWidget {
  const ReaderOnlineTranslatedPageChip({
    super.key,
    this.availableWidth = double.infinity,
  });

  final double availableWidth;

  static final TranslatedPagePresenter _surface = OnlineTranslatedPageSurface();
  static final OnlineTranslatedPageInput _input = OnlineTranslatedPageInput();

  @override
  Widget build(BuildContext context) {
    if (!ocrSupportedHere) return const SizedBox.shrink();
    final track = OnlineTranslatedPageTrack.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([TranslatedPageController.instance, track]),
      builder: (context, _) {
        if (LocalReadSession.instance.currentSource != null) {
          return const SizedBox.shrink();
        }
        if (!track.hasScope) return const SizedBox.shrink();
        final controller = TranslatedPageController.instance;
        final index = context.select<ReaderCubit, int>(
          (c) => c.state.currentSlot,
        );
        return _build(context, controller, index, track);
      },
    );
  }

  Widget _build(
    BuildContext context,
    TranslatedPageController controller,
    int index,
    OnlineTranslatedPageTrack track,
  ) {
    TranslatedPageChipState readState() => translatedPageChipState(
      phase: controller.phase,
      phaseIndex: controller.index,
      index: index,
      owned: controller.isOwned(index) || controller.isOverlayActive(index),
    );
    final state = readState();
    final display = translatedPageDisplayOf(
      overlayLabel: controller.overlayLabelFor(index),
    );
    bool inputReady() =>
        track.sourcePathFor(index) != null || track.totalPages > 0;

    return ExpressiveTranslateToolbarChip(
      availableWidth: availableWidth,
      currentIndex: index,
      totalPages: track.totalPages,
      state: state,
      display: display,
      source: _input,
      isOnline: true,
      cacheScope: track.scope,
      inputReady: inputReady(),
      stateListenable: track,
      stateBuilder: readState,
      displayBuilder: () => translatedPageDisplayOf(
        overlayLabel: controller.overlayLabelFor(index),
      ),
      onShowTranslatedPage: (pageIndex) async {
        await controller.ensureShown(
          source: _input,
          presenter: _surface,
          index: pageIndex,
        );
      },
      onToggleCurrentPage: () async {
        final downloader = OcrModelDownloadController.instance;
        if (downloader.isDownloading) {
          showInfoToast('OCR 权重下载中（${downloader.progressPercent}%），请稍候');
          return;
        }
        switch (translatedPageTapFor(readState())) {
          case TranslatedPageTap.wait:
            showInfoToast(
              controller.notice.isNotEmpty
                  ? controller.notice
                  : t.ocr.busyToast,
            );
            return;
          case TranslatedPageTap.toggle:
            break;
        }
        if (!inputReady()) {
          showErrorToast(t.reader.pageNotLoadedYet);
          return;
        }
        final ok = await controller.toggle(
          source: _input,
          presenter: _surface,
          index: index,
        );
        if (!ok && controller.lastError.isNotEmpty) {
          showErrorToast(controller.lastError);
        }
      },
    );
  }
}
