import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otoban_browser/otoban_browser.dart';
import 'package:venire_browser/venire_browser.dart';
import 'package:zephyr/service/notify/notify_gateway.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/registry/workspace_ids.dart';
import 'package:zephyr/workspace/registry/workspace_panel_registry.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_browser_lane.dart';

void main() {
  test(
    'browser navigation belongs to its workspace and is not persisted',
    () async {
      final first = WorkspaceCubit();
      final second = WorkspaceCubit();
      addTearDown(first.close);
      addTearDown(second.close);

      final firstUrl = Uri.parse('https://example.test/first');
      final secondUrl = Uri.parse('https://example.test/second');
      first.browserNavigation.value = (url: firstUrl, id: Object());
      second.browserNavigation.value = (url: secondUrl, id: Object());

      expect(first.browserNavigation.value?.url, firstUrl);
      expect(second.browserNavigation.value?.url, secondUrl);
      expect(
        first.browserNavigation.value?.id,
        isNot(same(second.browserNavigation.value?.id)),
      );
      expect(first.snapshot.toJson(), isNot(contains('browserNavigation')));
      expect(second.snapshot.toJson(), isNot(contains('browserNavigation')));
    },
  );

  testWidgets(
    'Rossi lane opens from selection menu, hands media to Reader, releases credentials, and reopens cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final workspace = WorkspaceCubit();
      addTearDown(workspace.close);
      final edits = TextEditingController(text: 'gallery.example.test/ch1');
      addTearDown(edits.dispose);

      final panelDef = WorkspacePanelRegistry.I.find(WorkspacePanelId.browser)!;
      final browserSide = WorkspacePanelRegistry.I
          .effectivePanelLayout(panelDef, workspace.state.board)
          .side;

      await tester.pumpWidget(
        BlocProvider.value(
          value: workspace,
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Builder(
                    builder: (context) => TextField(
                      controller: edits,
                      contextMenuBuilder: browserTextMenu(
                        label: browserLabel(context),
                        onOpen: (uri) =>
                            openRossiBrowser(context, initialUrl: uri),
                      ),
                    ),
                  ),
                  Expanded(
                    child: BlocBuilder<WorkspaceCubit, dynamic>(
                      builder: (context, _) {
                        final visible =
                            workspace.state.activePanel[browserSide.laneId] ==
                                WorkspacePanelId.browser &&
                            WorkspacePanelRegistry.I
                                .effectivePanelLayout(
                                  panelDef,
                                  workspace.state.board,
                                )
                                .visible;
                        if (!visible) return const SizedBox.shrink();
                        return EmbeddedBrowserLane(
                          cookieLookup: (uri) async => 'rossi=${uri.path}',
                          webViewBuilder: (_, tab, _) =>
                              Text('rossi-tab:${tab.url}'),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Selection menu preserves standard Copy and opens Rossi browser lane.
      await tester.tap(find.byType(TextField));
      edits.selection = TextSelection(
        baseOffset: 0,
        extentOffset: edits.text.length,
      );
      await tester.pump();
      final editableState = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      editableState.showToolbar();
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      final menuLabel = browserLabel(tester.element(find.byType(TextField)));
      expect(find.text(menuLabel), findsOneWidget);
      await tester.tap(find.text(menuLabel));
      await tester.pumpAndSettle();

      expect(
        workspace.state.activePanel[browserSide.laneId],
        WorkspacePanelId.browser,
      );
      expect(
        find.text('rossi-tab:https://gallery.example.test/ch1'),
        findsOneWidget,
      );

      // 2. Sending media hands off to Reader with session-scoped credentials.
      final pageUri = Uri.parse('https://gallery.example.test/ch1');
      final browser = tester.widget<OtobanBrowser>(find.byType(OtobanBrowser));
      final output = Directory.systemTemp.createTempSync('rossi-lane-test-');
      debugDownloadRootPath = output.path;
      addTearDown(() {
        debugDownloadRootPath = null;
        output.deleteSync(recursive: true);
      });
      final picked = OtobanMediaCollection(
        pageUri: pageUri,
        pageTitle: 'Chapter 1',
        referer: pageUri,
        items: [
          OtobanMediaItem(
            uri: Uri.parse('https://img.example.test/01.jpg'),
            type: OtobanMediaType.image,
            pageUri: pageUri,
            pageTitle: 'Chapter 1',
          ),
          OtobanMediaItem(
            uri: Uri.parse('https://vid.example.test/clip.mp4'),
            type: OtobanMediaType.video,
            pageUri: pageUri,
            pageTitle: 'Chapter 1',
          ),
        ],
      );
      browser.onSendToReader(picked);
      await tester.pumpAndSettle();
      expect(picked.isReleased, isTrue);

      final target = workspace.state.readerTarget;
      expect(target, isNotNull);
      expect(target!.from, 'webpage');
      final entry = ExternalReaderMediaRegistry.instance.lookup(
        'webpage',
        target.comicId,
      );
      expect(entry, isNotNull);
      expect(entry!.pageUrls, [
        'https://img.example.test/01.jpg',
        'https://vid.example.test/clip.mp4',
      ]);
      expect(entry.videoUrls, {'https://vid.example.test/clip.mp4'});
      expect(entry.onDownload, isNotNull);
      expect(output.listSync(), isEmpty);
      final imgHeaders = await entry.resolveHeadersFor(
        'https://img.example.test/01.jpg',
      );
      expect(imgHeaders['Cookie'], 'rossi=/01.jpg');
      expect(imgHeaders['Referer'], pageUri.toString());

      // 3. Closing Reader clears session credentials.
      workspace.closeReader();
      await tester.pump();
      expect(
        await entry.resolveHeadersFor('https://img.example.test/01.jpg'),
        isEmpty,
      );
      expect(await entry.onDownload!(), isFalse);

      // A playable playlist cannot be saved as a single file. Opting into
      // download reports the failure and leaves this Reader session usable.
      final auto = OtobanMediaCollection(
        pageUri: pageUri,
        pageTitle: 'Stream',
        downloadOnSend: true,
        items: [
          OtobanMediaItem(
            uri: Uri.parse('https://vid.example.test/stream.m3u8'),
            type: OtobanMediaType.video,
            pageUri: pageUri,
            pageTitle: 'Stream',
          ),
        ],
      );
      final feedback = Completer<String>();
      addTearDown(NotifyGateway.instance.detach);
      final message = await tester.runAsync(() async {
        NotifyGateway.instance.attach(
          (event) => feedback.complete(event.message),
        );
        browser.onSendToReader(auto);
        return feedback.future.timeout(const Duration(seconds: 5));
      });
      await tester.pumpAndSettle();
      expect(auto.isReleased, isTrue);
      expect(
        message,
        browserDownloadResult(
          tester.element(find.byType(OtobanBrowser)),
          success: false,
        ),
      );
      final next = workspace.state.readerTarget!;
      expect(next.comicId, isNot(target.comicId));
      final nextEntry = ExternalReaderMediaRegistry.instance.lookup(
        'webpage',
        next.comicId,
      )!;
      expect(nextEntry.onDownload, isNotNull);
      expect(nextEntry.pageUrls.single, endsWith('/stream.m3u8'));
      workspace.closeReader();
      await tester.pump();
      expect(await nextEntry.onDownload!(), isFalse);

      // 4. Exiting browser hides panel, rejects late send, and allows reopen.
      browser.onRequestExitBrowser?.call();
      await tester.pumpAndSettle();
      expect(find.byType(OtobanBrowser), findsNothing);
      expect(
        !WorkspacePanelRegistry.I
            .effectivePanelLayout(panelDef, workspace.state.board)
            .visible,
        isTrue,
      );

      final lateSelection = OtobanMediaCollection(
        pageUri: pageUri,
        pageTitle: 'Late',
        downloadOnSend: true,
        items: [
          OtobanMediaItem(
            uri: Uri.parse('https://img.example.test/late.jpg'),
            type: OtobanMediaType.image,
            pageUri: pageUri,
            pageTitle: 'Late',
          ),
        ],
      );
      browser.onSendToReader(lateSelection);
      await tester.pumpAndSettle();
      expect(lateSelection.isReleased, isTrue);
      expect(workspace.state.readerTarget, isNull);

      // Reopen cleanly with a new URL.
      final fieldContext = tester.element(find.byType(TextField));
      openRossiBrowser(
        fieldContext,
        initialUrl: Uri.parse('https://gallery.example.test/ch2'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('rossi-tab:https://gallery.example.test/ch2'),
        findsOneWidget,
      );
    },
  );
}
