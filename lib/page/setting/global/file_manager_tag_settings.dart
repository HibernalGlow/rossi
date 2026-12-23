import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/widgets/popup_select_field.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/workspace/service/file_manager_tag_dictionaries.dart';

class FileManagerTagSettings extends StatefulWidget {
  const FileManagerTagSettings({super.key});
  @override
  State<FileManagerTagSettings> createState() => _FileManagerTagSettingsState();
}

class _FileManagerTagSettingsState extends State<FileManagerTagSettings> {
  final dictionaries = FileManagerTagDictionaries.instance;

  @override
  void initState() {
    super.initState();
    dictionaries.attach(context.read<GlobalSettingCubit>(), _changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    dictionaries.detach(_changed);
    super.dispose();
  }

  void _change(void Function(List<String>) edit) {
    context.read<GlobalSettingCubit>().updateFileManagerSetting((s) {
      final paths = s.tagDictionaries.toList();
      edit(paths);
      return s.copyWith(tagDictionaries: paths.toSet().toList());
    });
  }

  Future<void> _pick() async {
    try {
      final files = await openFiles(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV / JSON', extensions: ['csv', 'json']),
        ],
      );
      if (!mounted || files.isEmpty) return;
      _change((paths) => paths.addAll(files.map((file) => file.path)));
    } catch (error) {
      if (mounted) {
        showErrorToast(
          '$error',
          title: t.settings.fileTagError,
          context: context,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<GlobalSettingCubit>();
    final setting = cubit.state.fileManagerSetting;
    final paths = setting.tagDictionaries;
    return SettingSectionCard(
      title: t.settings.fileTagDictionaries,
      icon: AppGlyphs.bookmark,
      children: [
        ListTile(
          title: Text(t.settings.fileTagOrder),
          trailing: FilledButton.tonal(
            onPressed: _pick,
            child: Text(t.common.add),
          ),
        ),
        for (var i = 0; i < paths.length; i++)
          ListTile(
            title: Text(
              p.basename(paths[i]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Tooltip(
              message: paths[i],
              child: Text(
                paths[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: t.settings.fileTagMoveUp,
                  onPressed: i > 0
                      ? () => _change((p) => p.insert(i - 1, p.removeAt(i)))
                      : null,
                  icon: const GlyphIcon(AppGlyphs.arrowUp),
                ),
                IconButton(
                  tooltip: t.settings.fileTagMoveDown,
                  onPressed: i + 1 < paths.length
                      ? () => _change((p) => p.insert(i + 1, p.removeAt(i)))
                      : null,
                  icon: const GlyphIcon(AppGlyphs.arrowDown),
                ),
                IconButton(
                  tooltip: t.common.remove,
                  onPressed: () => _change((p) => p.removeAt(i)),
                  icon: const GlyphIcon(AppGlyphs.close),
                ),
              ],
            ),
          ),
        if (dictionaries.errors.isNotEmpty)
          ListTile(
            title: Text(
              t.settings.fileTagError,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: Text(dictionaries.errors.join('\n')),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: PopupSelectField<String>(
            label: t.settings.fileTagMode,
            value: setting.tagDisplayMode,
            options: {
              'tag': t.settings.fileTagOriginal,
              'label': t.settings.fileTagTranslated,
              'both': t.settings.fileTagBoth,
            },
            onChanged: (mode) => cubit.updateFileManagerSetting(
              (s) => s.copyWith(tagDisplayMode: mode),
            ),
          ),
        ),
      ],
    );
  }
}
