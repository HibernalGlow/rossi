#!/usr/bin/env python3
"""从 poc/rossi-expressive.svg 生成「新的 Expressive」各平台图标资产。

**只新增，不覆盖**旧小狼（`poc/mask-upright.svg` 那一套）任何既有产物：
旧图标仍是默认样式，本脚本产出的 `*_expressive*` 供运行时切换使用。

产出：
- macOS Dock 备用图标：`macos/Runner/Assets.xcassets/DockIconExpressive.imageset/`
- 应用内 / 托盘：`asset/image/app-icon-expressive.png`、`app_icon_expressive.ico`、
  `menu_bar_icon_expressive.png`（macOS 菜单栏模板图：纯黑 + 透明底）
- Android 备用启动器图标：`mipmap-*/ic_launcher_expressive*.png` 与
  `mipmap-anydpi-v26/ic_launcher_expressive.xml`

用法:
    python3 script/build_expressive_icon.py [--source poc/rossi-expressive.svg]
"""

from __future__ import annotations

import argparse
import math
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

CANVAS = 1024
ART = 824  # macOS 图形边长，实测系统图标为画布的 80.5%
PAD = (CANVAS - ART) // 2  # 100
EXPONENT = 5.0  # 超椭圆指数，n=5 与 macOS squircle 轮廓拟合误差最小

MACOS_ART = ART
ICO_SIZES = [256, 128, 64, 48, 32, 16]

# 菜单栏模板图：18pt 的 4 倍，与既有 `menu_bar_icon.png` 保持同一画布约定。
TRAY_CANVAS = 72
TRAY_GLYPH_RATIO = 0.94
TRAY_INK = "#000000"

# Android 启动器图标的密度档。
ANDROID_LEGACY_DENSITIES = {
    "ldpi": 36,
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}
ANDROID_ADAPTIVE_DENSITIES = {
    "mdpi": 108,
    "hdpi": 162,
    "xhdpi": 216,
    "xxhdpi": 324,
    "xxxhdpi": 432,
}

# 自适应图标前景缩放：108dp 画布里只有 66dp 是安全圆，按 0.66 收进安全区，
# 倾斜漫画页与右上破框红气泡都不会被圆形 / 水滴形启动器裁掉。
ADAPTIVE_FOREGROUND_SCALE = 0.66

MACOS_IMAGESET = ROOT / "macos/Runner/Assets.xcassets/DockIconExpressive.imageset"
ASSET_DIR = ROOT / "asset/image"
ANDROID_RES = ROOT / "android/app/src/main/res"


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, check=True, capture_output=True, **kw)


def squircle_path(size: float, exponent: float, steps: int = 96) -> str:
    """生成超椭圆（squircle）路径，用于 macOS 裁切与描边。"""
    half = size / 2
    pts = []
    for i in range(steps * 4):
        t = i * 2 * math.pi / (steps * 4)
        ct, st = math.cos(t), math.sin(t)
        x = half * abs(ct) ** (2 / exponent) * (1 if ct >= 0 else -1)
        y = half * abs(st) ** (2 / exponent) * (1 if st >= 0 else -1)
        pts.append((round(PAD + half + x, 2), round(PAD + half + y, 2)))
    body = " ".join(f"{'M' if i == 0 else 'L'}{x},{y}" for i, (x, y) in enumerate(pts))
    return f"{body} Z"


def polar(cx: float, cy: float, R: float, amp: float, n: int, phase: float = 0.0,
          steps: int = 720) -> str:
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        r = R * (1 + amp * math.cos(n * (t - phase)))
        pts.append(f"{cx + r * math.cos(t):.2f} {cy + r * math.sin(t):.2f}")
    return "M" + " L".join(pts) + " Z"


def rounded_poly(pts: list[tuple[float, float]], r: float) -> str:
    """带圆角的多边形（二次贝塞尔转角）。"""
    def toward(a: tuple[float, float], b: tuple[float, float], d: float):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy)
        return (a[0] + dx / length * d, a[1] + dy / length * d)

    out = []
    for i in range(len(pts)):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
        a, b = toward(p1, p0, r), toward(p1, p2, r)
        head = "M" if i == 0 else "L"
        out.append(f"{head}{a[0]:.2f} {a[1]:.2f} Q{p1[0]} {p1[1]} {b[0]:.2f} {b[1]:.2f}")
    return " ".join(out) + " Z"


def read_layers(source: Path) -> tuple[str, str, str]:
    """拆出 `<defs>`、`layer-bg` 与 `layer-fg` 三段原始标记。"""
    svg = source.read_text(encoding="utf-8")

    defs_match = re.search(r"<defs>(.*?)</defs>", svg, re.S)
    bg_match = re.search(r'<g id="layer-bg">(.*?)</g>', svg, re.S)
    fg_start = svg.find('<g id="layer-fg">')
    if not defs_match or not bg_match or fg_start < 0:
        raise SystemExit(f"{source} 缺少 <defs> / layer-bg / layer-fg 结构")

    fg = svg[fg_start + len('<g id="layer-fg">'):]
    fg = fg[: fg.rfind("</g>")]
    return defs_match.group(1), bg_match.group(1), fg


def measure(path: Path) -> tuple[int, int, int, int]:
    """量出透明图形的实际包围盒 (w, h, x, y)。"""
    out = run(
        [
            "magick", str(path), "-alpha", "extract", "-fuzz", "2%",
            "-trim", "-format", "%wx%h%O", "info:",
        ]
    ).stdout.decode()
    w, h, x, y = re.match(r"(\d+)x(\d+)([+-]\d+)([+-]\d+)", out.strip()).groups()
    return int(w), int(h), int(x), int(y)


def svg_wrap(defs: str, body: str, extra_defs: str = "") -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{CANVAS}" height="{CANVAS}" '
        f'viewBox="0 0 {CANVAS} {CANVAS}">\n'
        f"  <defs>{defs}{extra_defs}</defs>\n"
        f"{body}\n"
        f"</svg>\n"
    )


def compose_macos(defs: str, bg: str, fg: str) -> str:
    """macOS Dock 图标：824 超椭圆裁切 + 柔和投影（对齐 build_app_icon.py 的网格）。"""
    tile = squircle_path(MACOS_ART, EXPONENT)
    extra = (
        f'<clipPath id="tile"><path d="{tile}"/></clipPath>'
        '<filter id="drop" x="-10%" y="-10%" width="120%" height="125%">'
        '<feGaussianBlur in="SourceAlpha" stdDeviation="12"/>'
        '<feOffset dy="10" result="off"/>'
        '<feComponentTransfer><feFuncA type="linear" slope="0.28"/></feComponentTransfer>'
        "</filter>"
    )
    body = (
        f'  <path d="{tile}" fill="#000000" filter="url(#drop)"/>\n'
        f'  <g clip-path="url(#tile)">\n'
        f"{bg}\n"
        f"{fg}\n"
        f"  </g>"
    )
    return svg_wrap(defs, body, extra)


def compose_android_legacy(defs: str, bg: str, fg: str) -> str:
    """Android legacy 图标：40px 内缩 + 圆角瓦片，避免启动器二次裁切时削掉气泡尖。"""
    inset = 40
    size = CANVAS - inset * 2
    extra = (
        f'<clipPath id="legacy"><rect x="{inset}" y="{inset}" width="{size}" '
        f'height="{size}" rx="190" ry="190"/></clipPath>'
    )
    body = (
        f'  <g clip-path="url(#legacy)">\n'
        f"{bg}\n"
        f"{fg}\n"
        f"  </g>"
    )
    return svg_wrap(defs, body, extra)


def compose_android_background(defs: str, bg: str) -> str:
    """自适应图标背景层：整张径向渐变场，不缩放。"""
    return svg_wrap(defs, f"  <g>\n{bg}\n  </g>")


def compose_android_foreground(defs: str, fg: str, box: tuple[int, int, int, int]) -> str:
    """自适应图标前景层：按 0.66 收进 66dp 安全圆，并把包围盒中心对齐画布中心。"""
    bw, bh, bx, by = box
    scale = ADAPTIVE_FOREGROUND_SCALE
    tx = CANVAS / 2 - scale * (bx + bw / 2)
    ty = CANVAS / 2 - scale * (by + bh / 2)
    body = f'  <g transform="translate({tx:.2f} {ty:.2f}) scale({scale})">\n{fg}\n  </g>'
    return svg_wrap(defs, body)


def tray_glyph_markup() -> str:
    """菜单栏模板图的剪影标记（1024 坐标系，未缩放）。

    18pt 下只留「倾斜漫画页 + 右上呼喊气泡」的大轮廓：格内用 evenodd 镂空，
    气泡里的四芒星也镂空，保证小尺寸仍可辨识。
    """
    page = rounded_poly([(-226, -288), (226, -288), (226, -110), (-226, -54)], 34)
    pill = "M-123 -112 A103 103 0 0 1 -20 -9 V185 A103 103 0 0 1 -226 185 V-9 A103 103 0 0 1 -123 -112 Z"
    cookie = polar(110, -20, 92, 0.07, 4, phase=math.pi / 4)
    burst = polar(0, 0, 150, 0.075, 12, phase=-math.pi / 2)
    tail = "M-70 92 L-128 168 L-6 128 Z"
    sparkle = polar(0, 0, 70, 0.42, 4, phase=0)

    return f"""  <g transform="translate(488 548) rotate(-7)">
    <path fill="{TRAY_INK}" fill-rule="evenodd" d="M-268 -330 h536 v660 h-536 Z {page} {pill} {cookie} M188 190 m-78 0 a78 78 0 1 0 156 0 a78 78 0 1 0 -156 0 Z"/>
  </g>
  <g transform="translate(748 296) rotate(8)">
    <path fill="{TRAY_INK}" fill-rule="evenodd" d="{burst} {tail} {sparkle}"/>
  </g>"""


def compose_tray(box: tuple[int, int, int, int]) -> str:
    """把剪影按包围盒居中缩进 TRAY_CANVAS 的正方形画布。

    变换写在 SVG 里由 rsvg 一次栅格化完成：先量 1024 主图包围盒，再按
    `TRAY_GLYPH_RATIO` 等比缩放并把包围盒中心对到画布中心。
    """
    bw, bh, bx, by = box
    scale = (TRAY_CANVAS * TRAY_GLYPH_RATIO) / max(bw, bh)
    tx = (TRAY_CANVAS - bw * scale) / 2 - bx * scale
    ty = (TRAY_CANVAS - bh * scale) / 2 - by * scale
    glyph = tray_glyph_markup()
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{TRAY_CANVAS}" '
        f'height="{TRAY_CANVAS}" viewBox="0 0 {TRAY_CANVAS} {TRAY_CANVAS}">\n'
        f'  <g transform="translate({tx:.4f} {ty:.4f}) scale({scale:.6f})">\n'
        f"{glyph}\n"
        f"  </g>\n"
        f"</svg>\n"
    )


def render(svg: str, work: Path, name: str, size: int = CANVAS) -> Path:
    src = work / f"{name}.svg"
    src.write_text(svg, encoding="utf-8")
    out = work / f"{name}.png"
    run(["rsvg-convert", "-w", str(size), "-h", str(size), str(src), "-o", str(out)])
    return out


def resample(src: Path, dst: Path, size: int) -> None:
    """-strip 去掉 tIME 等元数据，否则每次重跑都会产生只有时间戳差异的提交。"""
    dst.parent.mkdir(parents=True, exist_ok=True)
    run(["magick", str(src), "-filter", "lanczos", "-resize", f"{size}x{size}",
         "-strip", str(dst)])


def write_tray(work: Path) -> Path:
    """量出 1024 剪影主图包围盒，再按 TRAY_CANVAS 居中缩放输出模板图。"""
    glyph_master = render(svg_wrap("", tray_glyph_markup()), work, "tray_glyph")
    box = measure(glyph_master)
    print(f"剪影包围盒: {box[0]}x{box[1]} @ {box[2]},{box[3]}")
    dst = ASSET_DIR / "menu_bar_icon_expressive.png"
    src = work / "menu_bar_icon_expressive.svg"
    src.write_text(compose_tray(box), encoding="utf-8")
    run(["rsvg-convert", "-w", str(TRAY_CANVAS), "-h", str(TRAY_CANVAS),
         str(src), "-o", str(dst)])
    run(["magick", str(dst), "-strip", str(dst)])
    return dst


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", type=Path, default=ROOT / "poc/rossi-expressive.svg")
    args = ap.parse_args()

    source: Path = args.source
    if not source.is_absolute():
        source = ROOT / source

    defs, bg, fg = read_layers(source)

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)

        # 1. macOS Dock 备用图标（1x=512 / 2x=1024，Xcode imageset 约定）
        macos_master = render(compose_macos(defs, bg, fg), work, "macos_master")
        MACOS_IMAGESET.mkdir(parents=True, exist_ok=True)
        resample(macos_master, MACOS_IMAGESET / "app_icon_expressive_512.png", 512)
        resample(macos_master, MACOS_IMAGESET / "app_icon_expressive_1024.png", 1024)
        (MACOS_IMAGESET / "Contents.json").write_text(
            '{\n'
            '    "images": [\n'
            '        {\n'
            '            "idiom": "mac",\n'
            '            "filename": "app_icon_expressive_512.png",\n'
            '            "scale": "1x"\n'
            '        },\n'
            '        {\n'
            '            "idiom": "mac",\n'
            '            "filename": "app_icon_expressive_1024.png",\n'
            '            "scale": "2x"\n'
            '        }\n'
            '    ],\n'
            '    "info": {\n'
            '        "version": 1,\n'
            '        "author": "xcode"\n'
            '    }\n'
            '}\n',
            encoding="utf-8",
        )
        print(f"  -> {MACOS_IMAGESET.relative_to(ROOT)}")

        # 2. 应用内展示图 + Windows 多尺寸 ICO
        resample(macos_master, ASSET_DIR / "app-icon-expressive.png", 512)
        print(f"  -> {(ASSET_DIR / 'app-icon-expressive.png').relative_to(ROOT)}")
        sizes = ",".join(str(s) for s in ICO_SIZES)
        ico = work / "app_icon_expressive.ico"
        run(["magick", str(macos_master), "-define", f"icon:auto-resize={sizes}", str(ico)])
        (ASSET_DIR / "app_icon_expressive.ico").write_bytes(ico.read_bytes())
        print(f"  -> {(ASSET_DIR / 'app_icon_expressive.ico').relative_to(ROOT)}")

        # 3. macOS 菜单栏模板图
        write_tray(work)
        print(f"  -> {(ASSET_DIR / 'menu_bar_icon_expressive.png').relative_to(ROOT)}")

        # 4. Android legacy 六档
        legacy_master = render(compose_android_legacy(defs, bg, fg), work, "android_legacy")
        for dpi, size in ANDROID_LEGACY_DENSITIES.items():
            resample(legacy_master, ANDROID_RES / f"mipmap-{dpi}" / "ic_launcher_expressive.png", size)
        print("  -> android mipmap-*/ic_launcher_expressive.png")

        # 5. Android 自适应背景 / 前景
        adaptive_bg = render(compose_android_background(defs, bg), work, "adaptive_bg")
        # 前景包围盒按「只有前景」渲染一次量取，背景渐变场不参与居中计算。
        fg_only = render(svg_wrap("", f"  <g>\n{fg}\n  </g>"), work, "adaptive_fg_probe")
        fg_box = measure(fg_only)
        print(f"前景包围盒: {fg_box[0]}x{fg_box[1]} @ {fg_box[2]},{fg_box[3]}")
        adaptive_fg = render(
            compose_android_foreground(defs, fg, fg_box), work, "adaptive_fg"
        )
        for dpi, size in ANDROID_ADAPTIVE_DENSITIES.items():
            resample(adaptive_bg, ANDROID_RES / f"mipmap-{dpi}" / "ic_launcher_expressive_background.png", size)
            resample(adaptive_fg, ANDROID_RES / f"mipmap-{dpi}" / "ic_launcher_expressive_foreground.png", size)
        print("  -> android mipmap-*/ic_launcher_expressive_{background,foreground}.png")

        anydpi = ANDROID_RES / "mipmap-anydpi-v26" / "ic_launcher_expressive.xml"
        anydpi.parent.mkdir(parents=True, exist_ok=True)
        anydpi.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/ic_launcher_expressive_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_expressive_foreground" />\n'
            '</adaptive-icon>\n',
            encoding="utf-8",
        )
        print(f"  -> {anydpi.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
