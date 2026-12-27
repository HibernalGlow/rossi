import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/workspace/method/shelf_entry_actions.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/service/file_manager_tab_bridge.dart';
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
  bool _nativeMounted = false;
  bool _visible = false;
  Future<bool> Function(String)? _tabOpener;
  String? _location;
  int _generation = 0;

  @override
  void dispose() {
    FileManagerTabBridge.instance.detach(this);
    super.dispose();
  }

  void _check(Future<bool> Function() probe) {
    _probe = probe;
    _available = null;
    final generation = ++_generation;
    Future<bool>.sync(probe).catchError((Object _) => false).then((ok) {
      if (mounted && generation == _generation) setState(() => _available = ok);
    });
  }

  Future<void> _open(
    String source,
    String? page,
    String? bookNavigationJson,
  ) async {
    if (!mounted || _reading) return;
    _reading = true;
    try {
      await openFileManagerReader(
        context,
        source,
        page,
        navigationJson: bookNavigationJson,
      );
    } finally {
      _reading = false;
    }
  }

  Future<void> _toggleFavorite(
    String path,
    String name,
    bool isDirectory,
  ) async {
    final displayName = name.isNotEmpty ? name : p.basename(path);
    final added = await toggleLocalEntryFavorite(
      path: path,
      name: displayName,
      isDirectory: isDirectory,
    );
    if (!mounted) return;
    final label = isDirectory ? displayName : p.basenameWithoutExtension(path);
    showSuccessToast(
      added
          ? t.shelfMenu.favoriteAdded(title: label)
          : t.shelfMenu.favoriteRemoved(title: label),
      context: context,
    );
  }

  void _onNativeTabOpenerChanged(Future<bool> Function(String path)? opener) {
    _tabOpener = opener;
    if (!_visible || opener == null) {
      FileManagerTabBridge.instance.detach(this);
      return;
    }
    FileManagerTabBridge.instance.attach(this, (path) async {
      final ok = await opener(path);
      return ok ? FileManagerTabOpenOutcome.opened : FileManagerTabOpenOutcome.failed;
    });
  }

  void _fallback() {
    FileManagerTabBridge.instance.detach(this);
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
      _nativeMounted = false;
      return _flutter(chrome);
    }
    final settings = context
        .select<GlobalSettingCubit, FileManagerSettingState>(
          (cubit) => cubit.state.fileManagerSetting,
        );
    // Skwir is a full desktop manager. Respect Rossi's read-only switch.
    if (!settings.fileOperations) {
      FileManagerTabBridge.instance.detach(this);
      _nativeMounted = false;
      return _flutter(chrome);
    }
    final expanded = chrome.standalone || chrome.expanded;
    final visible =
        expanded &&
        bridge.activeModuleId == 'rossi' &&
        TickerMode.valuesOf(context).enabled &&
        Visibility.of(context);
    if (_visible != visible) {
      _visible = visible;
      _onNativeTabOpenerChanged(_tabOpener);
    }
    if (visible && _probe != probe) _check(probe);
    if (_available == false) {
      _nativeMounted = false;
      return _flutter(chrome);
    }

    Widget body = const SizedBox.shrink();
    // TickerMode also turns off when the user changes panels. Removing
    // the platform view then would drop the live search and all its tabs.
    _nativeMounted =
        expanded && _available == true && (visible || _nativeMounted);
    if (_nativeMounted) {
      Localizations.maybeLocaleOf(context);
      final locale = LocaleSettings.currentLocale.flutterLocale.toLanguageTag();
      final home =
          settings.openHomeOnStart &&
              settings.homeEnabled &&
              settings.homePath.isNotEmpty
          ? settings.homePath
          : null;
      final native = buildNative(
        initialPath: _location ?? home,
        locale: locale,
        penetrationEnabled: settings.newTabPenetration,
        openFolderInNewTab: settings.openFolderInNewTab,
        onOptionsChanged: ({
          bool? penetrationEnabled,
          bool? openFolderInNewTab,
        }) {
          if (!mounted) return;
          context.read<GlobalSettingCubit>().updateFileManagerSetting(
            (s) => s.copyWith(
              newTabPenetration: penetrationEnabled ?? s.newTabPenetration,
              openFolderInNewTab: openFolderInNewTab ?? s.openFolderInNewTab,
            ),
          );
        },
        onOpenEntry: _open,
        onToggleFavorite: _toggleFavorite,
        onTabOpenerChanged: _onNativeTabOpenerChanged,
        onLocationChanged: (path) => _location = path,
        onFailed: _fallback,
        onClose:
            chrome.onHide ?? (chrome.standalone ? _fallback : chrome.onToggle),
      );
      body = Offstage(
        offstage: !visible,
        child: ExcludeFocus(excluding: !visible, child: native),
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
