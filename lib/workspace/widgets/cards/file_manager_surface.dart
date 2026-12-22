import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_card.dart';
import 'package:zephyr/workspace/widgets/collapsible_card.dart';

/// Choose the owner before mounting FileManagerCard. Its initState starts
/// a directory session, so it must never sit underneath the platform view.
class FileManagerSurface extends StatefulWidget {
  const FileManagerSurface({super.key, required this.chrome});
  final WorkspaceCardChrome chrome;

  @override
  State<FileManagerSurface> createState() => _FileManagerSurfaceState();
}

class _FileManagerSurfaceState extends State<FileManagerSurface> {
  Future<bool> Function()? _probe;
  bool? _available;
  bool _reading = false;
  String? _location;
  int _generation = 0;

  void _check(Future<bool> Function() probe) {
    _probe = probe;
    _available = null;
    final generation = ++_generation;
    Future<bool>.sync(probe).catchError((Object _) => false).then((ok) {
      if (mounted && generation == _generation) setState(() => _available = ok);
    });
  }

  Future<void> _open(String source, String? page) async {
    if (!mounted || _reading) return;
    _reading = true;
    try {
      await openFileManagerReader(context, source, page);
    } finally {
      _reading = false;
    }
  }

  void _fallback() {
    if (mounted) setState(() => _available = false);
  }

  Widget _flutter(WorkspaceCardChrome c) => FileManagerCard(
    isExpanded: c.expanded,
    onToggle: c.onToggle,
    onMoveUp: c.onMoveUp,
    onMoveDown: c.onMoveDown,
    onHide: c.onHide,
    isStandalone: c.standalone,
  );

  @override
  Widget build(BuildContext context) {
    final chrome = widget.chrome;
    final bridge = VenireWorkspaceScope.maybeOf(context);
    final buildNative = bridge?.buildSkwirFileView;
    final probe = bridge?.isSkwirFileViewAvailable;
    if (bridge == null || buildNative == null || probe == null) {
      return _flutter(chrome);
    }
    final settings = context
        .select<GlobalSettingCubit, FileManagerSettingState>(
          (cubit) => cubit.state.fileManagerSetting,
        );
    // Skwir is a full desktop manager. Respect Rossi's read-only switch.
    if (!settings.fileOperations) return _flutter(chrome);
    final visible =
        (chrome.standalone || chrome.expanded) &&
        bridge.activeModuleId == 'rossi' &&
        TickerMode.valuesOf(context).enabled &&
        Visibility.of(context);
    if (visible && _probe != probe) _check(probe);
    if (_available == false) return _flutter(chrome);

    Widget body = const SizedBox.shrink();
    if (visible && _available == true) {
      final home =
          settings.openHomeOnStart &&
              settings.homeEnabled &&
              settings.homePath.isNotEmpty
          ? settings.homePath
          : null;
      body = buildNative(
        initialPath: _location ?? home,
        penetrationEnabled: settings.newTabPenetration,
        onOpenEntry: _open,
        onLocationChanged: (path) => _location = path,
        onFailed: _fallback,
        onClose:
            chrome.onHide ?? (chrome.standalone ? _fallback : chrome.onToggle),
      );
    }
    if (chrome.standalone) return body;
    return CollapsibleCard(
      cardId: WorkspaceCardRegistry.localFolder,
      title: t.workspace.fileBrowsing,
      icon: AppGlyphs.folderCopy,
      isExpanded: chrome.expanded,
      onToggle: chrome.onToggle,
      onMoveUp: chrome.onMoveUp,
      onMoveDown: chrome.onMoveDown,
      onHide: chrome.onHide,
      scrollContent: false,
      child: SizedBox(height: 540, child: body),
    );
  }
}
