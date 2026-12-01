#!/usr/bin/env python3
"""Rossi Mac 16 GB 低内存预算无 GUI 离线基准测试。

无需启动 Flutter App，直接在本机一键测量：
1. 当前 macOS 物理内存水位（总内存、占用率、可用内存、压力分档）；
2. Apple 系统翻译在 33 条真实漫画台词（corpus.json）上的整批/单条耗时与 `/usr/bin/time -l` Max RSS；
3. 输出端术语表后处理（与 Dart 侧 AppleTranslateBackend.applyGlossary 同口径）前后对比；
4. 与历史 `results.jsonl` 中本地 LLM（Hy-MT2 / Index-Translate / Sakura）的延迟与内存预算对照。

用法：
    python3 docs/mt-bench/mac_budget_bench.py
"""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
CORPUS_PATH = HERE / "corpus.json"
APPLE_SWIFT = HERE / "apple_bench.swift"
HISTORY_JSONL = HERE / "results.jsonl"

DEFAULT_GLOSSARY = """
# 修正 Apple 系统翻译常见漫画专名直译
危机合同=危机契约
危機契約=危机契约
ノラボス=野良波
リーリィ=莉莉
ナナ=娜娜
"""


def parse_glossary_rules(raw: str) -> list[tuple[str, str]]:
    sep = re.compile(r"=>|→|[=＝]")
    rules: list[tuple[str, str]] = []
    for line in raw.splitlines():
        t = line.strip()
        if not t or t.startswith("#"):
            continue
        m = sep.search(t)
        if not m or m.start() <= 0 or m.end() >= len(t):
            continue
        src = t[: m.start()].strip()
        dst = t[m.end() :].strip()
        if src and dst and src != dst:
            rules.append((src, dst))
    rules.sort(key=lambda pair: len(pair[0]), reverse=True)
    return rules


def apply_glossary(text: str, rules: list[tuple[str, str]]) -> str:
    cur = text
    for src, dst in rules:
        if src in cur:
            cur = cur.replace(src, dst)
    return cur


def read_macos_memory_snapshot() -> dict[str, object]:
    total_bytes = int(
        subprocess.check_output(["sysctl", "-n", "hw.memsize"], text=True).strip()
    )
    vm_out = subprocess.check_output(["vm_stat"], text=True)
    m_ps = re.search(r"page size of (\d+) bytes", vm_out)
    page_size = int(m_ps.group(1)) if m_ps else 16384

    def pages(label: str) -> int:
        m = re.search(rf"{re.escape(label)}:\s+(\d+)\.", vm_out)
        return int(m.group(1)) if m else 0

    free_p = pages("Pages free")
    inactive_p = pages("Pages inactive")
    purgeable_p = pages("Pages purgeable")
    wired_p = pages("Pages wired down")
    compressor_p = pages("Pages occupied by compressor")
    internal_p = pages("Anonymous pages")

    non_reclaimable = (wired_p + internal_p + compressor_p) * page_size
    reclaimable_sum = (free_p + purgeable_p + inactive_p) * page_size
    available = min(max(total_bytes - non_reclaimable, 0), reclaimable_sum)
    used_ratio = (total_bytes - available) / total_bytes if total_bytes else 0.0
    mib = 1024 * 1024
    gib = 1024 * mib
    if available < 1400 * mib or used_ratio >= 0.90:
        level = "Critical"
    elif available < 3 * gib or used_ratio >= 0.80:
        level = "Tight"
    else:
        level = "Normal"
    return {
        "total_gb": round(total_bytes / gib, 2),
        "available_gb": round(available / gib, 2),
        "used_pct": round(used_ratio * 100.0, 1),
        "level": level,
    }


def run_apple_bench() -> dict[str, object]:
    with tempfile.TemporaryDirectory(prefix="rossi_mac_bench_") as tmp:
        bin_path = Path(tmp) / "apple_bench"
        out_path = Path(tmp) / "apple_out.jsonl"
        subprocess.run(
            ["swiftc", "-O", str(APPLE_SWIFT), "-o", str(bin_path)],
            check=True,
            capture_output=True,
            text=True,
            timeout=60,
        )
        proc = subprocess.run(
            ["/usr/bin/time", "-l", str(bin_path), str(CORPUS_PATH), str(out_path)],
            capture_output=True,
            text=True,
            timeout=45,
        )
        rss_match = re.search(r"(\d+)\s+maximum resident set size", proc.stderr)
        max_rss_mb = round(int(rss_match.group(1)) / (1024 * 1024), 2) if rss_match else None
        batch_match = re.search(r"整批\s+\d+\s+条：(\d+)\s+ms", proc.stdout)
        batch_ms = int(batch_match.group(1)) if batch_match else None

        rows = []
        if out_path.exists():
            for line in out_path.read_text(encoding="utf-8").splitlines():
                if line.strip():
                    rows.append(json.loads(line))
        batch_rows = [r for r in rows if r.get("system") == "apple"]
        single_rows = [r for r in rows if r.get("system") == "apple-single"]
        single_ms = sorted(r["ms"] for r in single_rows if isinstance(r.get("ms"), int))
        rules = parse_glossary_rules(DEFAULT_GLOSSARY)
        glossary_diffs = []
        for r in batch_rows:
            before = r["out"]
            after = apply_glossary(before, rules)
            if before != after:
                glossary_diffs.append(
                    {"id": r["id"], "ja": r["ja"], "before": before, "after": after}
                )
        return {
            "returncode": proc.returncode,
            "stdout": proc.stdout.strip(),
            "max_rss_mb": max_rss_mb,
            "batch_ms": batch_ms,
            "count": len(batch_rows),
            "single_median_ms": single_ms[len(single_ms) // 2] if single_ms else None,
            "single_max_ms": single_ms[-1] if single_ms else None,
            "glossary_diffs": glossary_diffs,
        }


def summarize_history() -> list[dict[str, object]]:
    if not HISTORY_JSONL.exists():
        return []
    grouped: dict[str, list[dict[str, object]]] = defaultdict(list)
    for line in HISTORY_JSONL.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        row = json.loads(line)
        grouped[row["system"]].append(row)
    summary = []
    for sys_name, rows in sorted(grouped.items()):
        ms_list = sorted(int(r["ms"]) for r in rows if r.get("ms") is not None)
        if not ms_list:
            continue
        summary.append(
            {
                "system": sys_name,
                "count": len(rows),
                "total_ms": sum(ms_list),
                "median_ms": ms_list[len(ms_list) // 2],
            }
        )
    return summary


def main() -> None:
    print("=== 1. macOS 内存水位快照 ===")
    mem = read_macos_memory_snapshot()
    print(
        f"总内存: {mem['total_gb']} GB | 可用: {mem['available_gb']} GB | "
        f"占用: {mem['used_pct']}% | 压力档: {mem['level']}"
    )

    print("\n=== 2. Apple 系统翻译无 GUI 实测（33 条真实漫画台词） ===")
    apple = run_apple_bench()
    if apple["returncode"] != 0:
        print(f"Apple 探针未完成 (rc={apple['returncode']}): {apple['stdout']}")
    else:
        print(
            f"整批 {apple['count']} 条耗时: {apple['batch_ms']} ms | "
            f"单条中位: {apple['single_median_ms']} ms | 最慢: {apple['single_max_ms']} ms | "
            f"进程峰值 Max RSS: {apple['max_rss_mb']} MB"
        )
        if apple["glossary_diffs"]:
            print(f"输出端术语表后处理命中 {len(apple['glossary_diffs'])} 条：")
            for d in apple["glossary_diffs"]:
                print(f"  #{d['id']} {d['ja']}")
                print(f"      原译: {d['before']}")
                print(f"      修正: {d['after']}")

    print("\n=== 3. 历史基准同口径对照（docs/mt-bench/results.jsonl） ===")
    for row in summarize_history():
        print(
            f"  {row['system']:<24} 条数={row['count']:<3} "
            f"整批={row['total_ms']:>6} ms  中位={row['median_ms']:>4} ms/条"
        )


if __name__ == "__main__":
    main()
