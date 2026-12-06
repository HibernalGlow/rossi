import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart' show buildEmbeddedRossiReaderWidget;
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/page/setting/operation_binding/operation_binding_setting_page.dart';

/// 供 Venire 宿主壳（如 Ptilo「阅读器与操作」设置页）原地嵌入的 Rossi 阅读器设置卡片（ADR-0015 阶段 4）。
///
/// 直接读写 Rossi 的真实 `GlobalSettingCubit` 与 `operation_binding_core` 配置源，
/// 避免在 Ptilo 侧维护第二份平行的阅读模式 / 键位绑定设置。
class EmbeddedReaderSettingsPanel extends StatelessWidget {
  const EmbeddedReaderSettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final globalCubit = context.read<GlobalSettingCubit>();
    final state = context.watch<GlobalSettingCubit>().state;
    final read = state.readSetting;
    final opBinding = state.operationBindingSetting;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_rounded, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Rossi 图片与漫画阅读器（统一配置源）',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('Rossi 直连'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '所有修改直接写入 Rossi GlobalSettingCubit 与 operation_binding_core，与阅读器内设置实时同步。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '阅读模式',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in const [
                  (0, '条漫连续滚动'),
                  (1, '单页从左到右（LTR）'),
                  (2, '单页从右到左（RTL）'),
                ])
                  ChoiceChip(
                    label: Text(mode.$2),
                    selected: read.readMode == mode.$1,
                    onSelected: (_) => globalCubit.updateReadSetting(
                      (current) => current.copyWith(readMode: mode.$1),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '阅读背景',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final bg in const [
                  (ReaderBackgroundMode.auto, '跟随主题'),
                  (ReaderBackgroundMode.black, '纯黑'),
                  (ReaderBackgroundMode.white, '纯白'),
                  (ReaderBackgroundMode.grey, '深灰'),
                  (ReaderBackgroundMode.adaptive, '画面取色'),
                ])
                  ChoiceChip(
                    label: Text(bg.$2),
                    selected: read.readerBackgroundMode == bg.$1,
                    onSelected: (_) => globalCubit.updateReadSetting(
                      (current) =>
                          current.copyWith(readerBackgroundMode: bg.$1),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('双页并排阅读'),
              subtitle: const Text('横屏或宽屏视口下并排显示两页'),
              value: read.doublePageMode,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(doublePageMode: value),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('自动裁切页面白边'),
              subtitle: const Text('显示期智能放大内容区，不修改原图'),
              value: read.autoTrimPageMargins,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(autoTrimPageMargins: value),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('音量键翻页'),
              value: read.volumeKeyPageTurn,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(volumeKeyPageTurn: value),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('启用 Rossi 操作绑定引擎（operation_binding_core）'),
              subtitle: const Text('快捷键、鼠标手势与轮盘绑定在 Ptilo 阅读会话中同步生效'),
              value: opBinding.bindingsRuntime,
              onChanged: (value) => globalCubit.updateOperationBindingSetting(
                (current) => current.copyWith(bindingsRuntime: value),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey(
                    'rossi_embedded_open_full_reader_settings',
                  ),
                  onPressed: () => showReaderSettingsSheet(context),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('打开完整阅读器设置（超分 / OCR / 手势）'),
                ),
                FilledButton.icon(
                  key: const ValueKey('rossi_embedded_open_operation_binding'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            buildEmbeddedRossiReaderWidget(
                              const OperationBindingSettingPage(),
                            ) ??
                            const OperationBindingSettingPage(),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.keyboard_command_key_rounded,
                    size: 18,
                  ),
                  label: const Text('编辑键位与轮盘操作绑定'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
