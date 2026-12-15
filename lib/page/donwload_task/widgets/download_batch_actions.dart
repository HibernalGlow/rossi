import 'package:material_ui/material_ui.dart' hide Page;
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/widgets/download_task_tiles.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/widgets/popup_panel.dart';

/// 下载任务页标题栏的批量操作：全部开始 / 全部暂停 / 全部取消。
///
/// 统一使用 Venire MD3E [ConnectedButtonGroup]。
class DownloadBatchActions extends StatelessWidget {
  const DownloadBatchActions({super.key, required this.tasks});

  final List<DownloadTask> tasks;

  @override
  Widget build(BuildContext context) {
    final stateCodes = tasks.map(downloadTaskStateCode).nonNulls.toList();
    final canStartAll = stateCodes.contains('paused');
    final canPauseAll = stateCodes.any((code) => code != 'paused');
    final canCancelAll = tasks.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ConnectedButtonGroup(
        size: ConnectedButtonSize.xs,
        style: ConnectedButtonStyle.tonal,
        displayMode: ConnectedButtonDisplayMode.iconOnly,
        height: 32,
        spacing: 2,
        items: [
          ConnectedButtonItem(
            key: const ValueKey<String>('rossi_dl_batch_start'),
            label: Text(t.download.startAll),
            tooltip: t.download.startAll,
            icon: const GlyphIcon(AppGlyphs.play, size: 16),
            enabled: canStartAll,
            onPressed: canStartAll
                ? DownloadQueueManager.instance.resumeAllTasks
                : null,
          ),
          ConnectedButtonItem(
            key: const ValueKey<String>('rossi_dl_batch_pause'),
            label: Text(t.download.pauseAll),
            tooltip: t.download.pauseAll,
            icon: const GlyphIcon(AppGlyphs.pause, size: 16),
            enabled: canPauseAll,
            onPressed: canPauseAll
                ? DownloadQueueManager.instance.pauseAllTasks
                : null,
          ),
          ConnectedButtonItem(
            key: const ValueKey<String>('rossi_dl_batch_cancel'),
            label: Text(t.download.cancelAll),
            tooltip: t.download.cancelAll,
            icon: GlyphIcon(
              AppGlyphs.stopCircle,
              size: 16,
              color: canCancelAll
                  ? Theme.of(context).colorScheme.error
                  : null,
            ),
            enabled: canCancelAll,
            onPressed: canCancelAll
                ? () => _confirmCancelAll(context, tasks.length)
                : null,
          ),
        ],
      ),
    );
  }

  /// 取消会连带删掉本章已下载的散图，因此保留与单行「取消任务」一样的确认弹窗。
  void _confirmCancelAll(BuildContext context, int count) {
    showPopupPanel<void>(
      context: context,
      presentation: PopupPresentation.modal,
      builder: (dialogContext) => PopupPanel(
        title: Text(t.download.cancelAll),
        content: Text(t.download.cancelAllConfirm(count: count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              t.common.cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () {
              DownloadQueueManager.instance.cancelAllTasks();
              Navigator.of(dialogContext).pop();
            },
            child: Text(t.common.ok, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
