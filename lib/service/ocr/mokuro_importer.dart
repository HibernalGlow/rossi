import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:zephyr/src/rust/api/ocr.dart';

/// `.mokuro` 离线 OCR 元数据导入器（ADR-0025 Phase 2.3）。
///
/// 洁净室实现：只解析 `.mokuro` JSON 规范中的页面尺寸与文本块坐标/行文本，
/// 直接转换为 Rossi 的 [OcrPageResult]，从而跳过本地检测与识别阶段，
/// 无缝复用 Rossi 的翻译、术语表、擦字与双语台词栏管线。
class MokuroBook {
  const MokuroBook({
    required this.version,
    required this.title,
    required this.volume,
    required this.pages,
  });

  final String version;
  final String title;
  final String volume;
  final List<MokuroPage> pages;

  /// 从 JSON 字符串解析 `.mokuro` 文件。格式非法时抛出 [FormatException]。
  static MokuroBook parse(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('.mokuro 根节点必须是 JSON 对象');
    }
    final rawPages = decoded['pages'];
    if (rawPages is! List) {
      throw const FormatException('.mokuro 缺少 pages 数组');
    }
    final pages = <MokuroPage>[];
    for (final entry in rawPages) {
      final page = MokuroPage.tryParse(entry);
      if (page != null) pages.add(page);
    }
    return MokuroBook(
      version: '${decoded['version'] ?? ''}',
      title: '${decoded['title'] ?? ''}',
      volume: '${decoded['volume'] ?? ''}',
      pages: List<MokuroPage>.unmodifiable(pages),
    );
  }

  /// 从磁盘文件加载 `.mokuro`。
  static Future<MokuroBook> fromFile(File file) async =>
      parse(await file.readAsString());

  /// 按图片路径（先精确匹配相对路径，再按文件名匹配）查找对应页。
  MokuroPage? pageForImagePath(String imagePath) {
    final normalized = imagePath.replaceAll('\\', '/');
    final base = p.basename(normalized).toLowerCase();
    for (final page in pages) {
      if (page.imgPath.replaceAll('\\', '/') == normalized) return page;
    }
    for (final page in pages) {
      if (p.basename(page.imgPath.replaceAll('\\', '/')).toLowerCase() ==
          base) {
        return page;
      }
    }
    return null;
  }

  /// 按 0 基页号取页，越界返回 null。
  MokuroPage? pageAt(int index) =>
      (index >= 0 && index < pages.length) ? pages[index] : null;
}

class MokuroPage {
  const MokuroPage({
    required this.imgPath,
    required this.imgWidth,
    required this.imgHeight,
    required this.blocks,
  });

  final String imgPath;
  final int imgWidth;
  final int imgHeight;
  final List<MokuroBlock> blocks;

  static MokuroPage? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final imgPath = raw['img_path'];
    final w = raw['img_width'];
    final h = raw['img_height'];
    if (imgPath is! String || w is! num || h is! num) return null;
    final width = w.round();
    final height = h.round();
    if (width <= 0 || height <= 0) return null;

    final rawBlocks = raw['blocks'];
    final blocks = <MokuroBlock>[];
    if (rawBlocks is List) {
      for (final entry in rawBlocks) {
        final b = MokuroBlock.tryParse(entry);
        if (b != null) blocks.add(b);
      }
    }
    return MokuroPage(
      imgPath: imgPath,
      imgWidth: width,
      imgHeight: height,
      blocks: List<MokuroBlock>.unmodifiable(blocks),
    );
  }

  /// 直接转为 Rossi 的 [OcrPageResult]，零耗时跳过本地 OCR。
  OcrPageResult toOcrPageResult({String? erasedPath}) => OcrPageResult(
    blocks: [
      for (final b in blocks)
        if (b.joinedText.isNotEmpty) b.toOcrBlock(),
    ],
    pageWidth: imgWidth,
    pageHeight: imgHeight,
    detectMs: BigInt.zero,
    recognizeMs: BigInt.zero,
    inpaintMs: BigInt.zero,
    erasedPath: erasedPath,
    stageEps: const OcrStageEps(
      detect: 'mokuro',
      recognize: 'mokuro',
      inpaint: null,
    ),
  );
}

class MokuroBlock {
  const MokuroBlock({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.vertical,
    required this.fontSize,
    required this.lines,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final bool vertical;
  final double fontSize;
  final List<String> lines;

  String get joinedText =>
      lines.map((l) => l.trim()).where((l) => l.isNotEmpty).join();

  static MokuroBlock? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final box = raw['box'];
    if (box is! List || box.length != 4) return null;
    final coords = <double>[];
    for (final v in box) {
      if (v is! num) return null;
      coords.add(v.toDouble());
    }
    if (coords[2] <= coords[0] || coords[3] <= coords[1]) return null;

    final rawLines = raw['lines'];
    final lines = <String>[];
    if (rawLines is List) {
      for (final line in rawLines) {
        if (line is String) lines.add(line);
      }
    }
    final fontSize = raw['font_size'] is num
        ? (raw['font_size'] as num).toDouble()
        : 0.0;
    return MokuroBlock(
      x1: coords[0],
      y1: coords[1],
      x2: coords[2],
      y2: coords[3],
      vertical: raw['vertical'] != false,
      fontSize: fontSize,
      lines: List<String>.unmodifiable(lines),
    );
  }

  /// 转为 Rossi 的 8 点四角坐标 [OcrBlock]（左上/右上/右下/左下）。
  OcrBlock toOcrBlock() => OcrBlock(
    quad: Float32List.fromList([x1, y1, x2, y1, x2, y2, x1, y2]),
    text: joinedText,
    boxes: lines.isEmpty ? 1 : lines.length,
    truncated: false,
  );
}

/// 查找与漫画目录或归档同名的 `.mokuro` 伴随文件。
///
/// 按常见约定依次检查：
/// 1. `<dir>.mokuro`（目录同级同名文件）；
/// 2. `<dir>/<basename>.mokuro`（目录内同名文件）；
/// 3. 压缩包 `<archiveWithoutExt>.mokuro`。
Future<File?> findSidecarMokuro(String mangaPath) async {
  final clean = mangaPath.replaceAll(RegExp(r'[/\\]+$'), '');
  if (clean.isEmpty) return null;
  final candidates = <String>[
    '$clean.mokuro',
    p.join(clean, '${p.basename(clean)}.mokuro'),
    '${p.withoutExtension(clean)}.mokuro',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (await file.exists()) return file;
  }
  return null;
}
