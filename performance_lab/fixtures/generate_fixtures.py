#!/usr/bin/env python3
"""Deterministic synthetic fixture generator for Rossi Performance Lab.

Generates fixed-seed JSON, collection, and synthetic RGBA image payloads so
Dart, Rust, FRB, and Flutter benchmarks always measure identical inputs.
"""

from __future__ import annotations

import json
import os
import random
from pathlib import Path

SEED = 20261128
ROOT = Path(__file__).resolve().parent


def generate_json_fixtures(rng: random.Random) -> dict[str, int]:
    out_dir = ROOT / "json"
    out_dir.mkdir(parents=True, exist_ok=True)
    sizes = {}

    def make_comic_item(idx: int) -> dict:
        tags = [f"tag_{rng.randint(1, 200)}" for _ in range(5)]
        return {
            "id": f"comic_{idx:06d}",
            "title": f"合成漫画标题 第{idx}话 測試繁簡轉換與長文本截斷",
            "author": f"作者_{idx % 128}",
            "source": f"plugin_{idx % 8}",
            "pages": rng.randint(12, 64),
            "score": round(rng.uniform(3.0, 5.0), 2),
            "updatedAt": 1764000000 + idx * 60,
            "tags": tags,
        }

    targets = [
        ("payload_1kb.json", 5),
        ("payload_100kb.json", 480),
        ("payload_2mb.json", 9600),
    ]
    for filename, count in targets:
        payload = {
            "seed": SEED,
            "count": count,
            "items": [make_comic_item(i) for i in range(count)],
        }
        raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
        path = out_dir / filename
        path.write_text(raw, encoding="utf-8")
        sizes[filename] = len(raw.encode("utf-8"))
    return sizes


def generate_collection_fixtures(rng: random.Random) -> dict[str, int]:
    out_dir = ROOT / "collections"
    out_dir.mkdir(parents=True, exist_ok=True)
    # 100K deterministic integers (binary little-endian int32) for zero-overhead loading
    count = 100_000
    values = [rng.randint(0, 1_000_000) for _ in range(count)]
    path = out_dir / "ints_100k.json"
    raw = json.dumps(values, separators=(",", ":"))
    path.write_text(raw, encoding="utf-8")
    return {"ints_100k.json": len(raw.encode("utf-8"))}


def generate_image_fixtures() -> dict[str, int]:
    out_dir = ROOT / "images"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Deterministic synthetic 512x512 RGBA raw buffer (1 MB) for cross-language image ops
    width, height = 512, 512
    buf = bytearray(width * height * 4)
    for y in range(height):
        row_off = y * width * 4
        for x in range(width):
            off = row_off + x * 4
            buf[off] = (x * 3 + y) & 0xFF
            buf[off + 1] = (y * 5 + x) & 0xFF
            buf[off + 2] = ((x ^ y) * 7) & 0xFF
            buf[off + 3] = 255
    path = out_dir / "rgba_512x512.bin"
    path.write_bytes(buf)
    return {"rgba_512x512.bin": len(buf)}


def main() -> None:
    rng = random.Random(SEED)
    manifest = {
        "seed": SEED,
        "json": generate_json_fixtures(rng),
        "collections": generate_collection_fixtures(rng),
        "images": generate_image_fixtures(),
    }
    (ROOT / "manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )
    print(json.dumps(manifest, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
