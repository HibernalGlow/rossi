import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:venire_browser/venire_browser.dart';
import 'package:venire_media_player/venire_media_player.dart'
    show WebMediaSessionCredentials, assessWebMediaSource;
import 'package:zephyr/page/comic_read/view/comic_read.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/model/workspace_mode.dart';
import 'package:zephyr/workspace/registry/workspace_ids.dart';
import 'package:zephyr/workspace/registry/workspace_panel_registry.dart';

WorkspaceCubit? _maybeWorkspace(BuildContext context) {
  try {
    return BlocProvider.of<WorkspaceCubit>(context);
  } on FlutterError {
    return null;
  } on Object {
    return null;
  }
}

bool _isBrowserPanelActive(WorkspaceCubit workspace) {
  const id = WorkspacePanelId.browser;
  final registry = WorkspacePanelRegistry.I;
  final panel = registry.find(id);
  if (panel == null) return false;
  final layout = registry.effectivePanelLayout(panel, workspace.state.board);
  return layout.visible &&
      workspace.state.activePanel[layout.side.laneId] == id;
}

/// 仅使用发起操作的工作台和 Navigator，不读取全局最近活动窗口。
void openRossiBrowser(BuildContext context, {Uri? initialUrl}) {
  if (!context.mounted) return;
  final workspace = _maybeWorkspace(context);
  FocusScope.of(context).unfocus();
  if (workspace == null) {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (pageContext) => Scaffold(
            body: VenireBrowser(
              initialUrl: initialUrl,
              onRequestExitBrowser: () {
                if (pageContext.mounted &&
                    ModalRoute.isCurrentOf(pageContext) == true) {
                  Navigator.of(pageContext).pop();
                }
              },
              onSendToReader: (media) =>
                  unawaited(_openMobileReader(pageContext, media)),
            ),
          ),
        ),
      ),
    );
    return;
  }
  if (workspace.isClosed) return;
  const panel = WorkspacePanelId.browser;
  final registry = WorkspacePanelRegistry.I;
  final side = registry
      .effectivePanelLayout(registry.find(panel)!, workspace.state.board)
      .side;
  if (initialUrl != null) {
    workspace.browserNavigation.value = (url: initialUrl, id: Object());
  }
  workspace.setPanelVisible(panel, true, preserveOrder: true);
  workspace.setActivePanel(side.laneId, panel);
  if (workspace.state.mode == WorkspaceMode.edges) {
    workspace.setEdgeWorkholeOpen(side, true);
  } else if (workspace.state.layout.lanes[side.laneId]?.collapsed == true) {
    workspace.toggleLaneCollapsed(side.laneId);
  }
  workspace.activateLane(side.laneId);
}

class EmbeddedBrowserLane extends StatelessWidget {
  const EmbeddedBrowserLane({
    super.key,
    this.webViewBuilder,
    this.cookieLookup = otobanWebViewCookieLookup,
  });

  final OtobanTabWebViewBuilder? webViewBuilder;
  final OtobanCookieHeaderLookup cookieLookup;

  @override
  Widget build(BuildContext context) {
    final workspace = context.read<WorkspaceCubit>();
    return ValueListenableBuilder(
      valueListenable: workspace.browserNavigation,
      builder: (context, request, _) => VenireBrowser(
        initialUrl: request?.url,
        navigationId: request?.id,
        webViewBuilder: webViewBuilder,
        cookieLookup: cookieLookup,
        onRequestExitBrowser: () {
          if (!context.mounted || workspace.isClosed) return;
          const id = WorkspacePanelId.browser;
          final registry = WorkspacePanelRegistry.I;
          final panel = registry.find(id);
          if (panel == null) return;
          final side = registry
              .effectivePanelLayout(panel, workspace.state.board)
              .side;
          if (workspace.state.activePanel[side.laneId] != id) return;
          // Hide the browser panel. The existing panel strip selects its first
          // visible sibling, keeping the lane's own navigation state intact.
          workspace.setPanelVisible(id, false, preserveOrder: true);
        },
        onSendToReader: (selection) {
          if (!context.mounted ||
              workspace.isClosed ||
              !_isBrowserPanelActive(workspace)) {
            selection.release();
            return;
          }
          final entry = _takeSelection(selection);
          if (entry == null) return;
          workspace.openReader(
            ExternalReaderMediaRegistry.instance.buildReaderTarget(entry),
            onRelease: entry.onReaderClosed,
          );
        },
      ),
    );
  }
}

/// 每次选择独立身份，即使同一个网址在两个宿主同时打开也不会替换对方的会话。
ExternalReaderMediaEntry? _takeSelection(OtobanMediaCollection selection) {
  final credentials = WebMediaSessionCredentials();
  final pages = <String>[];
  final videos = <String>{};
  try {
    if (selection.isReleased) return null;
    for (final item in selection.items) {
      final url = item.uri.toString();
      if (item.isReleased ||
          item.uri.userInfo.isNotEmpty ||
          !assessWebMediaSource(url, mimeType: item.mimeType).transferable) {
        continue;
      }
      pages.add(url);
      if (item.type == OtobanMediaType.video) videos.add(url);
      credentials.setForUrl(
        url,
        cookieDomain: item.uri.host,
        referer: (item.referer ?? selection.referer)?.toString(),
        headers: {...selection.headers, ...item.headers},
      );
    }
    if (pages.isEmpty) return null;
    final title = selection.pageTitle.trim();
    return ExternalReaderMediaEntry(
      sourceId: 'webpage',
      comicId: 'rossi-${const Uuid().v4()}',
      title: title.isEmpty ? selection.pageUri.host : title,
      pageUrls: List.unmodifiable(pages),
      videoUrls: Set.unmodifiable(videos),
      mediaHeadersResolver: credentials.resolveForUrl,
      onReaderClosed: credentials.clear,
    );
  } finally {
    selection.release();
  }
}

Future<void> _openMobileReader(
  BuildContext context,
  OtobanMediaCollection media,
) async {
  if (!context.mounted || ModalRoute.isCurrentOf(context) != true) {
    media.release();
    return;
  }
  final entry = _takeSelection(media);
  if (entry == null) return;
  try {
    final target = ExternalReaderMediaRegistry.instance.buildReaderTarget(
      entry,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ComicReadPage(
          comicId: target.comicId,
          order: target.order,
          chapterId: target.chapterId,
          requestId: target.requestId,
          storageChapterId: target.storageChapterId,
          logicalKey: target.logicalKey,
          chapterExtern: target.chapterExtern,
          epsNumber: target.epsNumber,
          from: target.from,
          stringSelectCubit: target.stringSelectCubit,
          type: target.type,
          comicInfo: target.comicInfo,
        ),
      ),
    );
  } finally {
    await entry.onReaderClosed?.call();
  }
}
