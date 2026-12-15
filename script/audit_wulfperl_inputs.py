#!/usr/bin/env python3
"""Inventory Rossi Rust build inputs sourced from mImageViewer for Wulfperl extraction."""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUST = ROOT / "rust"
UPSTREAM = ROOT / "vendor/mimageviewer"
OUTPUT = ROOT / "docs/wulfperl-input-inventory.json"


def rust_sources() -> list[Path]:
    return sorted(RUST.rglob("*.rs"))


def main() -> None:
    items: list[dict[str, object]] = []
    mapping = json.loads((RUST / "local_core/upstream_sources.json").read_text())
    for entry in mapping:
        items.append({
            "kind": "ast_selected_source",
            "source": entry["upstream"],
            "consumer": entry["local"],
            "owner": "Wulfperl provenance and source extraction",
            "method": "syn AST selection from pinned upstream source",
            "verification": "cargo test -p rossi_local_core --test upstream_source_extraction",
            "id": entry["id"],
        })

    path_pattern = re.compile(r'#\[path\s*=\s*"\.\./\.\./\.\./vendor/mimageviewer/([^\"]+)"\]')
    for source in rust_sources():
        text = source.read_text(errors="replace")
        for upstream in path_pattern.findall(text):
            items.append({
                "kind": "direct_path_source",
                "source": upstream,
                "consumer": source.relative_to(ROOT).as_posix(),
                "owner": "Wulfperl source crate",
                "method": "Rust path module",
                "verification": "cargo test -p rossi_local_core",
            })

    for manifest in sorted(RUST.rglob("Cargo.toml")):
        text = manifest.read_text(errors="replace")
        for rel in re.findall(r'path\s*=\s*"([^\"]*vendor/mimageviewer[^\"]*)"', text):
            items.append({
                "kind": "cargo_path_dependency",
                "source": rel,
                "consumer": manifest.relative_to(ROOT).as_posix(),
                "owner": "Wulfperl crate distribution",
                "method": "Cargo path dependency",
                "verification": "cargo metadata --no-deps",
            })

    for source in rust_sources():
        text = source.read_text(errors="replace")
        for rel in re.findall(r'\.join\("(?:\.\./)+vendor/mimageviewer/([^\"]+)"\)', text):
            kind = "model_or_fixture"
            items.append({
                "kind": kind,
                "source": rel,
                "consumer": source.relative_to(ROOT).as_posix(),
                "owner": "Wulfperl manifest or test resources",
                "method": "fixed upstream revision with checksum for models, testdata copied with license for fixtures",
                "verification": "resource manifest and test fixture validation",
            })

    result = {
        "schema_version": 1,
        "upstream": "https://github.com/MikageSawatari/mimageviewer.git",
        "baseline_commit": "2d784d462da04ac8b5a83b92449af98a92e31a1e",
        "generated_by": "script/audit_wulfperl_inputs.py",
        "counts_by_kind": {},
        "items": items,
    }
    counts: dict[str, int] = {}
    for item in items:
        kind = str(item["kind"])
        counts[kind] = counts.get(kind, 0) + 1
    result["counts_by_kind"] = counts
    OUTPUT.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    print(f"wrote {OUTPUT.relative_to(ROOT)} ({len(items)} inputs)")
    print(json.dumps(counts, ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
