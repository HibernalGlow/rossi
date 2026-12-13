import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// 离线合并蒙版后的单色 Lottie 路径。每个顶点按 0.01 像素存位置、入切线和出切线。
/// 对应转换脚本 tool/nav_motion/pack.py。顺序按图标确定，隐藏栏目不会改变映射。
class NavFrames {
  static const count = 15;
  static const duration = Duration(milliseconds: 250);
  static const hold = Duration(milliseconds: 120);
  static const afterHold = 2 / count;
  static const icons = [
    Icons.home_outlined,
    Icons.cloud_outlined,
    Icons.menu_book_outlined,
    Icons.explore_outlined,
    Icons.apps_outlined,
  ];

  static final shared = _load();

  static Future<NavFrames?> _load() async {
    try {
      return NavFrames.decode(await rootBundle.load('asset/nav.frames'));
    } catch (e) {
      debugPrint('导航动画加载失败，使用静态图标 $e');
      return null;
    }
  }

  final Map<IconData, List<ui.Path>> paths;
  NavFrames._(this.paths);

  factory NavFrames.decode(ByteData data) {
    if (data.getUint32(0) != 0x4e415631) throw const FormatException('NAV1');
    var cursor = 4;
    int readCount() {
      final n = data.getUint16(cursor, Endian.little);
      cursor += 2;
      return n;
    }

    double coord() {
      final v = data.getInt16(cursor, Endian.little);
      cursor += 2;
      return v / 100;
    }

    ui.Path readFrame() {
      final path = ui.Path();
      final contours = readCount();
      for (var i = 0; i < contours; i++) {
        final vertices = readCount();
        final firstX = coord(), firstY = coord();
        final inX = firstX + coord(), inY = firstY + coord();
        var outX = firstX + coord(), outY = firstY + coord();
        path.moveTo(firstX, firstY);
        for (var j = 1; j < vertices; j++) {
          final x = coord(), y = coord();
          path.cubicTo(outX, outY, x + coord(), y + coord(), x, y);
          outX = x + coord();
          outY = y + coord();
        }
        path.cubicTo(outX, outY, inX, inY, firstX, firstY);
        path.close();
      }
      return path;
    }

    final frames = NavFrames._({
      for (final icon in icons)
        icon: List.generate(count, (_) => readFrame(), growable: false),
    });
    if (cursor != data.lengthInBytes) throw const FormatException('nav.frames');
    return frames;
  }
}

class NavFrameIcon extends StatelessWidget {
  const NavFrameIcon({
    super.key,
    required this.icon,
    required this.fallback,
    required this.size,
    required this.animation,
    this.color,
  });

  final IconData icon;
  final IconData fallback;
  final double size;
  final Animation<double> animation;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? IconTheme.of(context).color!;
    return FutureBuilder<NavFrames?>(
      future: NavFrames.shared,
      builder: (context, snapshot) {
        final paths = snapshot.data?.paths[icon];
        if (paths == null) return Icon(fallback, size: size, color: ink);
        return CustomPaint(
          size: Size.square(size),
          painter: _FramePainter(paths, animation, ink),
        );
      },
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.frames, this.animation, this.color)
    : super(repaint: animation);

  final List<ui.Path> frames;
  final Animation<double> animation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = (animation.value * frames.length)
        .floor()
        .clamp(0, frames.length - 1)
        .toInt();
    canvas.save();
    canvas.scale(size.width / 240);
    canvas.drawPath(frames[frame], Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      animation != old.animation || frames != old.frames || color != old.color;
}
