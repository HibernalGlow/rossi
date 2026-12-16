import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 首次订阅必须完整读完的倒计时秒数。
const int searchSubscriptionSortReminderSeconds = 5;

/// 订阅前的醒目提醒：图源支持排序时一定要先切成「按时间从新到旧」。
///
/// [requireCountdown] 为 true（首次订阅）时确认按钮要等满
/// [searchSubscriptionSortReminderSeconds] 秒才可用；之后只保留提醒，直接可确认。
/// 用户在倒计时结束前取消 / 关闭 / 下拉关闭，都不会置位「已完成」。
Future<bool?> showSearchSubscriptionSortReminderDialog(
  BuildContext context, {
  required bool requireCountdown,
}) {
  return showCalmDialog<bool>(
    context,
    title: t.searchSubscription.sortReminderTitle,
    icon: Icons.sort_rounded,
    tone: CalmTone.warning,
    maxWidth: 460,
    bodyBuilder: (dialogContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CalmStatusBanner(
          title: t.searchSubscription.sortReminderBody,
          tone: CalmTone.warning,
        ),
        if (requireCountdown) ...[
          const SizedBox(height: 10),
          Text(
            t.searchSubscription.sortReminderCountdownHint(
              seconds: searchSubscriptionSortReminderSeconds,
            ),
            style: TextStyle(
              fontSize: dialogContext.calmMetrics.caption,
              color: dialogContext.calm.text3,
              height: 1.35,
            ),
          ),
        ],
      ],
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(false),
      ),
      SearchSubscriptionCountdownConfirmButton(
        seconds: requireCountdown ? searchSubscriptionSortReminderSeconds : 0,
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    ],
  );
}

/// 订阅前确认：首次要等满倒计时，之后直接确认；确认成功才记住「已完成」。
///
/// 返回 true 表示用户确认可以继续订阅。
Future<bool> confirmSearchSubscriptionReminder(
  BuildContext context,
  WidgetRef ref,
) async {
  final firstTime = !ref
      .read(localPreferenceProvider)
      .searchSubscription
      .sortReminderCompleted;
  final confirmed = await showSearchSubscriptionSortReminderDialog(
    context,
    requireCountdown: firstTime,
  );
  if (confirmed != true) return false;
  if (firstTime) {
    await ref
        .read(localPreferenceProvider.notifier)
        .markSearchSubscriptionSortReminderCompleted();
  }
  return true;
}

/// 倒计时确认按钮：倒计时期间禁用并显示剩余秒数，结束后变回普通确认。
class SearchSubscriptionCountdownConfirmButton extends StatefulWidget {
  const SearchSubscriptionCountdownConfirmButton({
    super.key,
    required this.seconds,
    required this.onConfirm,
  });

  /// 需要等待的秒数；0 表示立即可用。
  final int seconds;

  final VoidCallback onConfirm;

  @override
  State<SearchSubscriptionCountdownConfirmButton> createState() =>
      _SearchSubscriptionCountdownConfirmButtonState();
}

class _SearchSubscriptionCountdownConfirmButtonState
    extends State<SearchSubscriptionCountdownConfirmButton> {
  late int _remaining = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    if (_remaining <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _remaining--);
      if (_remaining <= 0) {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _remaining > 0;
    return CalmButton(
      label: waiting
          ? t.searchSubscription.sortReminderCountdownLabel(seconds: _remaining)
          : t.common.confirm,
      variant: CalmButtonVariant.primary,
      onPressed: waiting ? null : widget.onConfirm,
    );
  }
}
