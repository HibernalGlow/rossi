import 'package:material_ui/material_ui.dart' hide Page;
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/widgets/download_task_tiles.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/widgets/popup_panel.dart';

/// 构造下载任务页顶部工作区可自定义批量动作（全部开始 / 全部暂停 / 重试失败 / 全部取消）。
List<VenireTopWorkspaceActionSpec> buildDownloadBatchActionSpecs(
  BuildContext context,
  List<DownloadTask> tasks,
) {
  final stateCodes = tasks.map(downloadTaskStateCode).nonNulls.toList();
  final canStartAll = stateCodes.contains('paused');
  final canPauseAll = stateCodes.any((code) => code != 'paused');
  final canRetryFailed = stateCodes.contains('failed');
  final canCancelAll = tasks.isNotEmpty;

  return <VenireTopWorkspaceActionSpec>[
    VenireTopWorkspaceActionSpec(
      id: 'start-all',
      key: const ValueKey<String>('rossi_dl_batch_start'),
      label: t.download.startAll,
      tooltip: t.download.startAll,
      icon: const GlyphIcon(AppGlyphs.play, size: 16),
      enabled: canStartAll,
      onPressed: canStartAll
          ? DownloadQueueManager.instance.resumeAllTasks
          : null,
    ),
    VenireTopWorkspaceActionSpec(
      id: 'pause-all',
      key: const ValueKey<String>('rossi_dl_batch_pause'),
      label: t.download.pauseAll,
      tooltip: t.download.pauseAll,
      icon: const GlyphIcon(AppGlyphs.pause, size: 16),
      enabled: canPauseAll,
      onPressed: canPauseAll
          ? DownloadQueueManager.instance.pauseAllTasks
          : null,
    ),
    VenireTopWorkspaceActionSpec(
      id: 'retry-failed',
      key: const ValueKey<String>('rossi_dl_batch_retry_failed'),
      label: t.download.retryFailedParts,
      tooltip: t.download.retryFailedParts,
      icon: const GlyphIcon(AppGlyphs.refresh, size: 16),
      enabled: canRetryFailed,
      defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
      onPressed: canRetryFailed
          ? DownloadQueueManager.instance.retryAllFailedTasks
          : null,
    ),
    VenireTopWorkspaceActionSpec(
      id: 'cancel-all',
      key: const ValueKey<String>('rossi_dl_batch_cancel'),
      label: t.download.cancelAll,
      tooltip: t.download.cancelAll,
      icon: GlyphIcon(
        AppGlyphs.stopCircle,
        size: 16,
        color: canCancelAll ? Theme.of(context).colorScheme.error : null,
      ),
      enabled: canCancelAll,
      onPressed: canCancelAll
          ? () => _confirmCancelAll(context, tasks.length)
          : null,
    ),
  ];
}

/// 下载任务页标题栏的批量操作：全部开始 / 全部暂停 / 重试失败 / 全部取消。
///
/// 统一接入 Venire MD3E [VenireCustomizableActionGroup]。
class DownloadBatchActions extends StatelessWidget {
  const DownloadBatchActions({
    super.key,
    required this.tasks,
    this.rules = const [],
    this.displayMode = ConnectedButtonDisplayMode.iconOnly,
    this.onOpenCustomize,
  });

  final List<DownloadTask> tasks;
  final List<VenireTopWorkspaceItemRule> rules;
  final ConnectedButtonDisplayMode displayMode;
  final VoidCallback? onOpenCustomize;

  @override
  Widget build(BuildContext context) {
    return VenireCustomizableActionGroup(
      specs: buildDownloadBatchActionSpecs(context, tasks),
      rules: rules,
      displayMode: displayMode,
      onOpenCustomize: onOpenCustomize,
      customizeActionLabel: '自定义下载顶栏',
      overflowTooltip: t.common.more,
      size: ConnectedButtonSize.xs,
      height: 32,
      spacing: 2,
      autoOverflow: false,
    );
  }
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
