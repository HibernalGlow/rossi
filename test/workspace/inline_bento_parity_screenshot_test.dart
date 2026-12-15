import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/page/comic_info/widgets/comic_inline_details_surface.dart';
import 'package:zephyr/src/rust/api/file_manager/types.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_inline_details.dart';
import 'package:zephyr/workspace/widgets/library_view/library_entry.dart';

const _fontFamily = 'PingFang SC';
const _shotPhase = String.fromEnvironment('SHOT_PHASE', defaultValue: 'after');
const _outDir =
    '/Users/glow/Base/Code/Freya/Venire/docs/parity/screenshots/inline_bento_detail';

Future<void> _loadFonts() async {
  final fontCandidates = [
    '/System/Library/Fonts/PingFang.ttc',
    '/System/Library/Fonts/STHeiti Light.ttc',
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
  ];
  for (final path in fontCandidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader(_fontFamily)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
  final iconCandidates = [
    '/opt/homebrew/Caskroom/flutter/3.47.4/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final path in iconCandidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

ThemeData _buildTheme() {
  final base = VenireTheme.build(
    brightness: Brightness.dark,
    preset: VenirePalettePreset.fuyunjian,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: _fontFamily),
  );
}

Future<void> _captureBoundary(
  WidgetTester tester,
  GlobalKey key,
  String filename,
) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('$_outDir/$filename').writeAsBytesSync(byteData!.buffer.asUint8List());
  });
}

FileManagerEntry _fmEntry(String name, {bool folder = false, int size = 1024}) =>
    FileManagerEntry(
      name: name,
      path: '/Volumes/BOX/Comics/$name',
      isDir: folder,
      isArchive: !folder,
      isImage: false,
      isVideo: false,
      isAudio: false,
      hasChildren: folder,
      penetratable: false,
      size: BigInt.from(size),
      modifiedSecs: 1700000000,
      childNames: const [],
    );

FileManagerTreeRow _fmRow(
  FileManagerEntry entry,
  int depth, {
  bool expanded = false,
}) => FileManagerTreeRow(
  path: entry.path,
  name: entry.name,
  entry: entry,
  depth: depth,
  expanded: expanded,
  loading: false,
  mayHaveChildren: entry.isDir,
  isActive: false,
);

Widget _legacyTagChip(
  ColorScheme scheme,
  String label, {
  bool isFavorite = false,
  bool isFavoriteTag = false,
}) {
  return ActionChip(
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    avatar: isFavorite
        ? const Icon(Icons.favorite_rounded, size: 16)
        : isFavoriteTag
        ? const Text('#')
        : null,
    backgroundColor: isFavorite
        ? scheme.secondaryContainer
        : isFavoriteTag
        ? scheme.tertiaryContainer
        : scheme.surfaceContainerLow,
    shape: const StadiumBorder(),
    side: BorderSide.none,
    onPressed: () {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('capture Rossi comic inline details ($_shotPhase)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final theme = _buildTheme();
    final scheme = theme.colorScheme;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Scaffold(
          backgroundColor: scheme.surface,
          body: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              color: scheme.surface,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: ComicInlineDetailsSurface(
                  onClose: () {},
                  operations: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.menu_book_rounded),
                        label: const Text('继续阅读 · 第 12 话'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () {},
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('下载'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () {},
                        icon: const Icon(Icons.star_rounded),
                        label: const Text('已收藏'),
                      ),
                    ],
                  ),
                  tools: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.notifications_none_rounded),
                        label: const Text('追更'),
                      ),
                      TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('刷新信息'),
                      ),
                      TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.cloud_outlined),
                        label: const Text('云端收藏'),
                      ),
                    ],
                  ),
                  metadata: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '标签',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _legacyTagChip(scheme, '白面鸮', isFavorite: true),
                          _legacyTagChip(scheme, '明日方舟', isFavoriteTag: true),
                          _legacyTagChip(scheme, '全彩画集'),
                          _legacyTagChip(scheme, '单行本'),
                          _legacyTagChip(scheme, 'C105'),
                        ],
                      ),
                    ],
                  ),
                  description: Text(
                    '收录音律联觉与冬日巡礼系列未公开线稿、分镜草图与完稿插画，共 64 页高分辨率扫描版本。',
                    style: theme.textTheme.bodyMedium,
                  ),
                  preview: ComicInlinePreviewGallery(
                    mediaKey: 'demo-comic',
                    count: 4,
                    itemBuilder: (_, i) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            scheme.primaryContainer,
                            scheme.tertiaryContainer,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '预览页 ${i + 1}',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  chapters: ComicInlineChapterBoard(
                    count: 8,
                    onReverse: () {},
                    itemBuilder: (_, i) => Card.filled(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Text('第 ${i + 1} 话 · 冬日来信'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _captureBoundary(tester, boundaryKey, 'comic_inline_$_shotPhase.png');
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture Rossi file manager inline details ($_shotPhase)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final theme = _buildTheme();
    final scheme = theme.colorScheme;
    final parent = _fmEntry('Arknights_Artbooks_2026', folder: true);
    final sub1 = _fmEntry(
      'Arknights_Artbooks_2026/Vol_01_Fuyunjian',
      folder: true,
    );
    final file1 = _fmEntry(
      'Arknights_Artbooks_2026/Vol_01_Fuyunjian/cover_01.cbz',
    );
    final file2 = _fmEntry(
      'Arknights_Artbooks_2026/Vol_01_Fuyunjian/sketchbook.zip',
    );
    final sub2 = _fmEntry(
      'Arknights_Artbooks_2026/Vol_02_Endfield',
      folder: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Scaffold(
          backgroundColor: scheme.surface,
          body: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              color: scheme.surface,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: FileManagerInlineDetails(
                  entry: parent,
                  tree: FileManagerTreeSnapshot(
                    rows: [
                      _fmRow(parent, 1, expanded: true),
                      _fmRow(sub1, 2, expanded: true),
                      _fmRow(file1, 3),
                      _fmRow(file2, 3),
                      _fmRow(sub2, 2, expanded: false),
                    ],
                    hasPending: false,
                  ),
                  statisticsLabel: '24 项 · 1.82 GB',
                  isFavorite: true,
                  onClose: () {},
                  onToggle: (_) {},
                  onOpen: (_) {},
                  onToggleFavorite: () {},
                  onDelete: () {},
                  onDeletePermanently: () {},
                  trashRestoreSupported: true,
                  rowBuilder: (e) => LibraryEntry(key: e.path, title: e.name),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _captureBoundary(
      tester,
      boundaryKey,
      'file_manager_inline_$_shotPhase.png',
    );
    expect(tester.takeException(), isNull);
  });
}
