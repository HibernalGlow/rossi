import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart' show buildEmbeddedRossiReaderWidget;
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/page/setting/operation_binding/operation_binding_setting_page.dart';
import 'package:zephyr/page/setting/ptilo_reader_settings_transfer.dart';

import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireSurfaceCard, VenireSwitchListTile;
/// 供 Venire 宿主壳（如 Ptilo「阅读器与操作」设置页）原地嵌入的 Rossi 阅读器设置卡片（ADR-0015 阶段 4）。
///
/// Reuses the same settings and widgets for either the Rossi or Ptilo profile.
class EmbeddedReaderSettingsPanel extends StatelessWidget {
  const EmbeddedReaderSettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final globalCubit = context.read<GlobalSettingCubit>();
    final state = context.watch<GlobalSettingCubit>().state;
    final read = state.readSetting;
    final opBinding = state.operationBindingSetting;
    final labels = context.t.embeddedReader;

    return VenireSurfaceCard(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GlyphIcon(AppGlyphs.openBook, fill: 1.0, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    labels.title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (globalCubit is EmbeddedReaderSettingsCubit)
              PtiloReaderSettingsTransfer(profile: globalCubit),
            const SizedBox(height: 14),
            Text(
              labels.readMode,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in [
                  (0, labels.webtoon),
                  (1, labels.leftToRight),
                  (2, labels.rightToLeft),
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
              labels.background,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final bg in [
                  (ReaderBackgroundMode.auto, labels.themeBackground),
                  (ReaderBackgroundMode.black, labels.black),
                  (ReaderBackgroundMode.white, labels.white),
                  (ReaderBackgroundMode.grey, labels.grey),
                  (ReaderBackgroundMode.adaptive, labels.adaptive),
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
            VenireSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(labels.doublePage),
              subtitle: Text(labels.doublePageHint),
              value: read.doublePageMode,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(doublePageMode: value),
              ),
            ),
            VenireSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(labels.trim),
              subtitle: Text(labels.trimHint),
              value: read.autoTrimPageMargins,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(autoTrimPageMargins: value),
              ),
            ),
            VenireSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(labels.volumeKeys),
              value: read.volumeKeyPageTurn,
              onChanged: (value) => globalCubit.updateReadSetting(
                (current) => current.copyWith(volumeKeyPageTurn: value),
              ),
            ),
            VenireSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(labels.enableBindings),
              subtitle: Text(labels.enableBindingsHint),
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
                  icon: const GlyphIcon(AppGlyphs.sliders, size: 18),
                  label: Text(labels.fullSettings),
                ),
                FilledButton.icon(
                  key: const ValueKey('rossi_embedded_open_operation_binding'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            buildEmbeddedRossiReaderWidget(
                              const OperationBindingSettingPage(),
                              readerSettings: globalCubit,
                            ) ??
                            BlocProvider<GlobalSettingCubit>.value(
                              value: globalCubit,
                              child: const OperationBindingSettingPage(),
                            ),
                      ),
                    );
                  },
                  icon: const GlyphIcon(AppGlyphs.keyboard, size: 18),
                  label: Text(labels.editBindings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
