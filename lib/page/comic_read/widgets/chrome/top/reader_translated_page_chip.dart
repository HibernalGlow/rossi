import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translate_detail_popover.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translation_editor.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_status.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/widgets/toast.dart';

/// 顶栏上的本地漫画「译文」连接胶囊（对齐 `ReaderUpscaleStatusChip` 展开面板交互）。
class ReaderTranslatedPageChip extends StatelessWidget {
  const ReaderTranslatedPageChip({
    super.key,
    this.availableWidth = double.infinity,
  });

  final double availableWidth;

  @override
  Widget build(BuildContext context) {
    if (!ocrSupportedHere) return const SizedBox.shrink();
    final source = LocalReadSession.instance.currentSource;
    final presenter = LocalReadSession.instance.presenter;
    if (source == null || presenter == null) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        TranslatedPageController.instance,
        presenter,
      ]),
      builder: (context, _) {
        final controller = TranslatedPageController.instance;
        final index = context.select<ReaderCubit, int>(
          (c) => c.state.currentSlot,
        );
        final state = translatedPageChipState(
          phase: controller.phase,
          phaseIndex: controller.index,
          index: index,
          owned: controller.isOwned(index) || controller.isOverlayActive(index),
          bypassed: presenter.isOriginalPreview,
        );
        return _build(context, controller, source, presenter, index, state);
      },
    );
  }

  Widget _build(
    BuildContext context,
    TranslatedPageController controller,
    PageSource source,
    GpuPresentController presenter,
    int index,
    TranslatedPageChipState state,
  ) {
    final display = translatedPageDisplayOf(
      overlayLabel: controller.overlayLabelFor(index),
    );
    final canEdit =
        state == TranslatedPageChipState.showing &&
        presenter.editableTranslationLayer(index) != null;
    final cacheScope = switch (source) {
      final TranslationScopeBearing bearing => bearing.translationCacheScope,
      _ => source.path.isNotEmpty ? source.path : null,
    };

    return ExpressiveTranslateToolbarChip(
      availableWidth: availableWidth,
      currentIndex: index,
      totalPages: source.pageCount,
      state: state,
      display: display,
      source: source,
      isOnline: false,
      cacheScope: cacheScope,
      onEditTranslation: canEdit
          ? () => showReaderTranslationEditor(
              context: context,
              presenter: presenter,
              index: index,
            )
          : null,
      onToggleCurrentPage: () async {
        switch (translatedPageTapFor(state)) {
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
        final ok = await controller.toggle(
          source: source,
          presenter: TranslatedPagePresenter.of(presenter),
          index: index,
        );
        if (!ok && controller.lastError.isNotEmpty) {
          showErrorToast(controller.lastError);
        }
      },
    );
  }
}
