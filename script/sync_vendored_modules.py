#!/usr/bin/env python3
"""检查 rust/wulfperl 里「搬进来」的 mImageViewer 模块与上游的偏离。

直接编译的纯模块与 AST 切片不保存本地函数体副本；上游源码选择在
rust/wulfperl/upstream_sources.json 中，Cargo 负责接口校验。
人工移植在 PORTS 中登记归一化偏离，按行比较。
所有能力的来源/差异/责任登记在 docs/mimageviewer-reuse-inventory.json 中：
改写、切片和未实现模块也从 reviewed_at 追踪上游变更，新能力漏登记会失败。
比较通过不证明完整后端链路等价；详见 docs/mimageviewer-reuse-audit.md。

用法
----
    python script/sync_vendored_modules.py            # 出报告
    python script/sync_vendored_modules.py --diff     # 附上游原始 diff
    python script/sync_vendored_modules.py --bump <rev>   # 同步成功后更新 pin

退出码：0 = 无需处理；1 = 上游有变更或发现未记录的偏离（需要人看）。
"""

from __future__ import annotations

import argparse
import difflib
import re
import subprocess
import sys
from pathlib import Path

import json
import os

from mimage_reuse_inventory import check_inventory

REPO = Path(__file__).resolve().parent.parent
VENDOR = Path(os.environ.get("WULFPERL_UPSTREAM_CHECKOUT", ""))


def require_upstream_checkout() -> Path:
    if not VENDOR.is_dir():
        raise SystemExit(
            "WULFPERL_UPSTREAM_CHECKOUT must point to an mImageViewer checkout "
            "when running the upstream comparison; Rossi builds do not need it."
        )
    return VENDOR

# ── 移植清单 ────────────────────────────────────────────────────────────────
#
# `pinned_at`：本地这份是从上游哪个 commit 搬的。**同步成功后要更新它**。
#
# `upstream_normalize` / `local_strip` / `upstream_strip` / `drop_lines`：把两侧源码
#   归一化成「可比形态」用的替换。**每加一条本地偏离，就要在这里加一条**，否则脚本
#   会把已知偏离误报成「上游改了」。字段含义：
#     upstream_normalize  上游 → 本地形态（本地对上游做的等价改写）
#     local_strip         本地独有的整段（上游没有）
#     upstream_strip      上游独有、本地刻意未搬的整段
#     drop_lines          两侧都要丢掉的行（本地新增的 import）
PORTS = [
    {
        "upstream": "src/folder_tree.rs",
        "local": "rust/wulfperl/src/folder_tree.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"\bpub\(crate\)", "pub"),
            # v4.1.0：上游把导航用的 bool 换成 NavigationArchivePolicy 三值枚举；
            # 本仓没有独立窗口消费者，保持 bool，比较时把枚举形态映射回来。
            (r"pub archive_policy: NavigationArchivePolicy,", "pub include_convertible_archives: bool,"),
            (
                r"archive_policy: if settings\.archive_file_handling_ignores_convertible\(\) \{\s*"
                r"NavigationArchivePolicy::IgnoreConvertible\s*\} else \{\s*"
                r"NavigationArchivePolicy::AllSupported\s*\},",
                "include_convertible_archives: !settings.archive_file_handling_ignores_convertible(),",
            ),
            (r"archive_policy: NavigationArchivePolicy::AllSupported,", "include_convertible_archives: true,"),
            (r"archive_policy: NavigationArchivePolicy::IgnoreConvertible,", "include_convertible_archives: false,"),
            # 导航层未搬 ⇒ 它带来的 import 也不在本地（区间丢弃后仍留在文件头）。
            (r"use std::cell::RefCell;\nuse std::collections::\{HashMap, HashSet\};", "use std::collections::HashSet;"),
            # v4.6：Windows 路径比较复用上游 separator-aware 身份键；Unix 保留大小写。
            (
                r"pub use crate::path_key::eq_keep_drive as path_eq;",
                "pub fn path_eq(a: &Path, b: &Path) -> bool {\n"
                "#[cfg(windows)] { crate::path_key::eq_keep_drive(a, b) }\n"
                "#[cfg(not(windows))] { a == b }\n}",
            ),
            (r"#\[derive\(Clone, Debug, PartialEq\)\]\npub struct FolderTreeOptions", "#[derive(Clone, Copy, Debug, PartialEq)]\npub struct FolderTreeOptions"),
            (r"\b(options|opts)\.clone\(\)", r"\1"),
            (r"#\[test\]\n    fn path_eq_ignores_separator", "#[cfg(windows)]\n    #[test]\n    fn path_eq_ignores_separator"),
            # EPUB/LibRaw 与上游持久化的类型可见性尚未接入本仓运行时。
            (r"    pub file_type_visibility: crate::file_type_visibility::FileTypeVisibility,\n", ""),
            (r"    pub skip_epub_if_pdf_exists: bool,\n", ""),
            (r"    pub include_epub: bool,\n", ""),
            (r"            file_type_visibility: [^\n]*\n", ""),
            (r"            skip_epub_if_pdf_exists: [^\n]*\n", ""),
            (r"            include_epub: [^\n]*\n", ""),
            # v4.8.1（866c01f68）：skip_zip 布尔升级为 same_name_folder_book 三态，
            # 本仓随上游接入（settings 同步换字段，迁移走 canonicalize）。
            # 下面三条把 pin 版的旧字段形态映射到新字段（head 侧已无 skip_zip，
            # 规则无匹配、幂等）。
            (r"    pub skip_zip: bool,\n", "    pub same_name_folder_book: crate::same_name_folder_book::SameNameFolderBookPolicy,\n"),
            (r"            skip_zip: settings\.skip_zip_if_folder_exists,\n", "            same_name_folder_book: settings.same_name_folder_book,\n"),
            (r"            skip_zip: true,\n", "            same_name_folder_book: Default::default(),\n"),
            # show_hidden_files 只服务未搬的导航层 listing_candidates 概念，
            # 本仓无消费者，随字段剥离（同上方 EPUB 三条的处理）。
            (r"    pub show_hidden_files: bool,\n", ""),
            (r"            show_hidden_files: settings\.show_hidden_files,\n", ""),
            (r"            show_hidden_files: false,\n", ""),
            (r"pub fn is_paged_document_path\(path: &Path\) -> bool \{[\s\S]*?\n\}\n", ""),
            (r"is_zip_extension\(&ext\) \|\| is_paged_document_path\(path\)", "is_zip_extension(&ext) || is_pdf_extension(&ext)"),
            # Unix 的反斜杠/大小写不能使用 Catalog 的 Windows 风格归一化键。
            (r"crate::path_key::normalize_keep_drive", "crate::fs_entry::directory_visit_key"),
            (
                r"a\.to_string_lossy\(\)\.to_lowercase\(\) == b\.to_string_lossy\(\)\.to_lowercase\(\)",
                "#[cfg(windows)]\n{\ncrate::path_key::eq_keep_drive(a, b)\n}\n"
                "#[cfg(not(windows))]\n{\na == b\n}",
            ),
            (r"#\[test\]\n(\s*)fn path_eq_case_insensitive", r"#[cfg(windows)]\n#[test]\n\1fn path_eq_case_insensitive"),
            (r'\.join\("testdata/archives/rar-multipart-filename-regression"\)',
             '.join("testdata/archives/rar-multipart-filename-regression")'),
            # 上游 61471572 把树排序独立成 FolderTreeSortOrder + settings.folder_tree_sort_order；
            # 本仓不拆独立设置（要连带设置存储与 Dart 开关，属新功能），比较时映射回 SortOrder。
            (r"crate::settings::FolderTreeSortOrder", "crate::settings::SortOrder"),
            (r"settings\.folder_tree_sort_order", "settings.sort_order"),
            # 6f720e42 把 last_descendant_dir 提给上游别的模块用；本仓没有消费者，保持私有。
            (r"pub fn last_descendant_dir", "fn last_descendant_dir"),
            # 本地扩展名表多了 wbp/apng 两个别名（重命名的 WebP 与 PNG 容器），
            # 视频表与图像判定改走 media_formats 单一正本。
            (
                r'"jpg", "jpeg", "png", "webp", "bmp", "gif",',
                '"jpg", "jpeg", "png", "webp", "wbp", "apng", "bmp", "gif",',
            ),
            (
                r"SUPPORTED_VIDEO_EXTENSIONS: &\[&str\] = &\[[^\]]*\]",
                "SUPPORTED_VIDEO_EXTENSIONS: &[&str] = crate::page_order::VIDEO_EXTENSIONS",
            ),
            (
                r"if SUPPORTED_EXTENSIONS\.contains\(&ext_lower\) \{\s*return true;\s*\}\s*"
                r"crate::susie_loader::supports_extension\(ext_lower\)",
                "crate::media_formats::is_image_ext(ext_lower)\n"
                "        || crate::susie_loader::supports_extension(ext_lower)",
            ),
            (
                r"\(include_video && SUPPORTED_VIDEO_EXTENSIONS\.contains\(&ext_lower\.as_str\(\)\)\)",
                "(include_video && crate::media_formats::is_video_ext(&ext_lower))",
            ),
            # 上游的 DFS/兄弟导航用例用数字降序 + chapterNN；本仓用 NameDesc + aaa/bbb/ccc，
            # 因为 SortOrder 没有 NumericDesc，且想同时钉住「名字降序不靠自然序」。
            (r'for name in \["chapter1", "chapter2", "chapter10"\] \{', 'for name in ["aaa", "bbb", "ccc"] {'),
            (r"sort_order: crate::settings::SortOrder::NumericDesc,", "sort_order: crate::settings::SortOrder::NameDesc,"),
            (r'\["chapter10", "chapter2", "chapter1"\]', '["ccc", "bbb", "aaa"]'),
            (r'assert_eq!\(first\.file_name\(\)\.unwrap\(\), "chapter10"\);', 'assert_eq!(first.file_name().unwrap(), "ccc");'),
            (r'assert_eq!\(second\.file_name\(\)\.unwrap\(\), "chapter2"\);', 'assert_eq!(second.file_name().unwrap(), "bbb");'),
        ],
        "local_strip": [
            # 与上面 upstream_strip 同一条区间：本仓保留 c633825c 之前的导航实现，
            # 两侧一起丢掉后才比较剩下的部分（见 §8.1）。
            (r"(pub fn is_convertible_archive_path\(path: &Path\) -> bool \{[\s\S]*?\n\}\n)[\s\S]*?(\npub fn path_eq)", r"\1\2"),
            # 新增 Unix 平台回归测试；上游 Windows 测试仍参与比较。
            (r"\n\s*#\[cfg\(not\(windows\)\)\]\n\s*#\[test\]\n\s*fn unix_paths_preserve_case_and_backslashes\(\) \{[^}]*\}", ""),
            # v4.8.1 三态策略用例的本地移植：上游原版因依赖 sorted_subdirs_for_nav
            # 的落点断言被整体剥离（见 upstream_strip），等价移植版一起丢出比较。
            # 注意缩进：本地 tests.rs 是独立文件、条目 0 缩进；上游侧在 mod tests 内 4 缩进。
            (r"\n/// 上游 same_name_folder_book_navigation_and_excluded_current_anchor 的移植[\s\S]*?\n\}\n", "\n"),
            # 既有移植：没有 checkout 测试数据时跳过上游 RAR 样本用例。
            (r'\s*if !fixture\.is_dir\(\) \{\s*eprintln!\(\s*"skip: upstream RAR fixture is not checked out: \{\}"\s*,\s*fixture\.display\(\)\s*\);\s*return;\s*\}', ""),
        ],
        "upstream_strip": [
            # 枚举本体 + 它的 impl（本仓没有 NavigationArchivePolicy）。
            (
                r"\n#\[derive\(Clone, Copy, Debug, PartialEq, Eq\)\]\npub enum NavigationArchivePolicy "
                r"\{[\s\S]*?\n\}\n\nimpl NavigationArchivePolicy \{[\s\S]*?\n\}\n",
                "",
            ),
            # 这两个用例依赖本仓刻意未拆的独立树排序（6 模式枚举 + 独立设置），未搬。
            (r"\n\s*#\[test\]\n\s*fn folder_tree_sort_order_covers_all_six_modes_and_date_ties\(\)[\s\S]*?\n    \}\n", ""),
            (r"\n\s*#\[test\]\n\s*fn folder_tree_options_ignore_list_sort_and_use_the_independent_tree_setting\(\)[\s\S]*?\n    \}\n", ""),
            # ── 2026-09-28（pin → 8d95fffe / v4.1.0）：上游 c633825c 的导航层整段列为刻意未搬 ──
            # 上游为「独立窗口里的 RAR 用 Ctrl+↑/↓ 跳本」重写了 folder_should_stop …
            # sorted_subdirs_for_nav_observed 这一族（+802/−43）：新增 NavigationArchivePolicy、
            # FolderNavLanding(Kind)、FolderNavDecisionMemo、resolve_folder_nav_landing，
            # 并给每个导航入口加了 _with_context / _with_memo 变体。它依赖本仓没有的
            # archive_cache::ArchiveCacheDb（= G-02）与「独立窗口」拥有者；本仓的上下本走
            # book_navigation.rs，这一族除一个用例外**没有生产消费者**。
            # 代价（要人工记得）：被这一条同时挡掉的还有 walk_dirs_* 与 sorted_subdirs，
            # 它们的改动以后要人工读上游。理由见 docs/local-core-vendored-modules.md §8.1。
            (
                r"(pub fn is_convertible_archive_path\(path: &Path\) -> bool \{[\s\S]*?\n\}\n)[\s\S]*?(\npub fn path_eq)",
                r"\1\2",
            ),
            # EPUB 和新 visibility 的回归依赖本仓没有的运行时边界，随能力一起未搬。
            (r"\n\s*#\[test\]\n\s*fn (?:epub_file_is_resolved_as_openable_without_parent_fallback|paged_document_navigation_skips_same_name_epub_with_pdf|epub_ignore_removes_epub_but_keeps_pdf_and_archive_navigation_candidates)\(\)[\s\S]*?\n    \}\n", ""),
            (r"\n#\[cfg\(test\)\]\nmod file_type_visibility_navigation_tests \{[\s\S]*", ""),
            # v4.8.1（866c01f68 / 4b6bc7ab6）的新用例：
            # 三态投影用例的落点断言依赖 sorted_subdirs_for_nav（未搬的导航层），
            # 整条剥离；候选投影的等价断言已移植进本地 tests.rs（同名用例）。
            # hidden_same_name_qualification_tests 整模依赖 crate::app::folder_scan /
            # book_materialization / rating_sort（未搬），随实现剥离。
            (r"\n    #\[test\]\n    fn same_name_folder_book_navigation_and_excluded_current_anchor\(\)[\s\S]*?\n    \}\n", ""),
            (r"\n#\[cfg\(all\(test, windows\)\)\]\nmod hidden_same_name_qualification_tests \{[\s\S]*", ""),
            # 上游为导航层新增的 11 个 rar_nav_* 用例（真实 RAR 夹具 + 独立窗口），随实现一起未搬。
            (r"\n\s*#\[test\]\n\s*fn rar_nav_[\s\S]*?\n    \}\n", ""),
        ],
        "drop_lines": [],
    },
    {
        "upstream": "src/fs_entry.rs",
        "local": "rust/wulfperl/src/fs_entry.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"\bpub\(crate\)", "pub"),
            (
                r"fn classify_special_dir_entry\(\s*_entry: &DirEntry,\s*_file_type: &FileType,?\s*\) -> std::io::Result<DirEntryKind> \{\s*Ok\(DirEntryKind::Other\)\s*\}",
                """fn classify_special_dir_entry(entry: &DirEntry, file_type: &FileType) -> std::io::Result<DirEntryKind> {
                    if file_type.is_symlink() {
                        let metadata = std::fs::metadata(entry.path())?;
                        if metadata.is_dir() { return Ok(DirEntryKind::ReparseDirectory); }
                        if metadata.is_file() { return Ok(DirEntryKind::File); }
                    }
                    Ok(DirEntryKind::Other)
                }""",
            ),
            (
                r"crate::path_key::normalize_keep_drive\(&resolved\)",
                "#[cfg(windows)] { crate::path_key::normalize_keep_drive(&resolved) }\n"
                "#[cfg(not(windows))] { resolved.to_string_lossy().into_owned() }",
            ),
        ],
        "local_strip": [],
        "upstream_strip": [],
        "drop_lines": [],
    },
    {
        "upstream": "src/filename_sort.rs",
        "local": "rust/wulfperl/src/filename_sort.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [(r"\bpub\(crate\)", "pub")],
        "local_strip": [],
        "upstream_strip": [],
        "drop_lines": [],
    },
    {
        "upstream": "src/fs_page_load_scheduler.rs",
        "local": "rust/wulfperl/src/page_load_scheduler.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            # 偏离 1：跨 crate 必须 pub。上游一律 pub(crate)。
            (r"\bpub\(crate\)", "pub"),
            # 偏离 2：上游走 serde_json 的 perf，本地走轻量 perf_sink。
            (r"crate::perf::is_enabled\b", "crate::perf_sink::is_enabled"),
            (r"crate::perf::event\b", "crate::perf_sink::event"),
            (r"serde_json::Value::from", "PerfValue::from"),
            # 偏离 3：stats() 从 #[cfg(test)] 提升为 pub（FRB 层要在调试页显示在跑几个解码）。
            (r"#\[cfg\(test\)\]\n[ \t]*pub fn stats\(", "pub fn stats("),
            # 偏离 3b：本仓 rustfmt 把这两条 perf 字段并成单行。
            (
                r'\(\s*"total_limit",\s*PerfValue::from\(FS_PAGE_LOAD_TOTAL_PERMITS\),\s*\)',
                '("total_limit", PerfValue::from(FS_PAGE_LOAD_TOTAL_PERMITS))',
            ),
            (
                r'PerfValue::from\(\s*'
                r'FS_PAGE_LOAD_TOTAL_PERMITS - FS_PAGE_LOAD_HIGH_RESERVED_PERMITS,\s*\)',
                'PerfValue::from(FS_PAGE_LOAD_TOTAL_PERMITS - FS_PAGE_LOAD_HIGH_RESERVED_PERMITS)',
            ),
            # 偏离 4：单文件超 1000 行，测试体整体搬到 page_load_scheduler/tests/cases.rs。
            # **代价**：脚本从此不比这部分内容，跟版时必须人工读那个文件。
            (r"#\[cfg\(test\)\]\nmod tests \{[\s\S]*", "#[cfg(test)]\nmod tests {\n    mod cases;\n}"),
        ],
        "local_strip": [
            # 偏离 4：本地补的 Default（clippy 的 new_without_default）。
            (r"impl Default for FsPageLoadScheduler \{\n[\s\S]*?\n\}\n\n", ""),
        ],
        "upstream_strip": [
            # v4.8.1（5a7d3523e，backlog 1.114）：上游为 PDF 拦截测试加的
            # test-only 辅助——rerender probe 注册真实 ticket 但不取 permit，
            # 用它做终态清理。本仓没有 rerender probe（上游 app 层），
            # 无消费者，不搬。
            (
                r"    /// Intercepted tests have no worker to acquire/drop a permit\.[\s\S]*?\n    \}\n",
                "",
            ),
        ],
        "drop_lines": [
            "use crate::perf_sink::PerfValue;",
        ],
    },
    {
        "upstream": "src/app/prefetch_policy.rs",
        "local": "rust/wulfperl/src/prefetch_policy.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"\bpub\(crate\)", "pub"),
        ],
        "local_strip": [
            # 本地新增：本模块的纯函数测试（搬自上游 src/app/tests.rs，
            # 上游把这个文件自己的测试混在 App 的测试里，本文件本身无测试）。
            (r"\n#\[cfg\(test\)\]\nmod tests \{[\s\S]*$", "\n"),
        ],
        # 上游该文件末尾是 UI 指示器数据模型（给 egui 画点用 + 日文 tooltip），
        # 刻意没搬 —— 我们的 UI 在 Flutter 侧、由 Dart 自己画。比对时从上游侧删掉。
        "upstream_strip": [
            (r"/// フルスクリーンの AI 先読み表示で使うページ単位の状態。[\s\S]*$", ""),
        ],
        "drop_lines": [],
        # 未搬段的起点，用于抽取「上游在这段里新增/删掉了哪些函数」——
        # 那可能是新长出来的纯策略能力，值得搬。
        "unported_section_start": "/// フルスクリーンの AI 先読み表示で使うページ単位の状態。",
    },
    {
        "upstream": "src/auto_aspect.rs",
        "local": "rust/wulfperl/src/auto_aspect.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"\bpub\(crate\)", "pub"),
            # 偏离 2：测试里的行尾注释翻成中文（行尾带注释的行算代码行，不参与注释差异）。
            (r"// 32/4 = 8 ぴったり", "// 32/4 = 8 正好"),
            (r"// 36/4 = 9 で 25% ルール", "// 36/4 = 9，走 25% 规则"),
            (r"// 96/4 = 24 上限ぴったり", "// 96/4 = 24 正好到上限"),
            (r"// 上限でクリップ", "// 按上限裁剪"),
            (r"// 上限維持", "// 维持上限"),
        ],
        "local_strip": [],
        "upstream_strip": [],
        "drop_lines": [],
    },
    {
        "upstream": "src/page_split.rs",
        "local": "rust/wulfperl/src/page_split.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            # 偏离 1: B3 几何解耦，替换 eframe::egui 为本地无依赖纯几何类型与别名
            (r"use eframe::egui;", "use egui_compat as egui;"),
            # 偏离 2: Rotation 重定向到本地 rotation 模块
            (r"crate::rotation_db::Rotation", "crate::rotation::Rotation"),
            # 偏离 3: inverse_uv 重定向到本地 rotation 模块
            (r"crate::displayed_image_transform::inverse_uv", "crate::rotation::inverse_uv"),
            # 偏离 4: 本仓 rustfmt 把这条调用并回一行
            (r"=\s*\n\s*(crate::rotation::inverse_uv\()", r"= \1"),
            # 偏离 5: 测试里的断言消息翻成中文（注释差异不参与比较，但这几行是代码行）
            (r'\.expect\("6 がステップ列に無い"\)', '.expect("6 不在步骤列中")'),
            (
                r'"\{mode:\?\} の is_split と from_spread_mode が食い違っている"',
                '"{mode:?} 的 is_split 与 from_spread_mode 不一致"',
            ),
        ],
        "local_strip": [
            # 本地 B3 纯几何结构体与兼容别名定义
            (r"// ── B3 几何类型剥离 ──[\s\S]*?use egui_compat as egui;\n\n// ── 上游核心逻辑 ──\n", "use egui_compat as egui;\n"),
        ],
        "upstream_strip": [],
        "drop_lines": [],
    },
    {
        "upstream": "src/folder_pane.rs",
        "local": "rust/wulfperl/src/folder_pane.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            # 偏离 1：跨 crate 必须 pub。上游一律 pub(crate)。
            (r"\bpub\(crate\)", "pub"),
            # 偏离 2：驱动器枚举委托给本地 file_tree::get_available_roots()
            (r"crate::known_folders::available_drives\(\)", "available_drives()"),
            # 偏离 3：上游走 serde_json 的 perf，本地走轻量 perf_sink。
            (r"crate::perf::is_enabled\b", "crate::perf_sink::is_enabled"),
            (r"crate::perf::event\b", "crate::perf_sink::event"),
            (r"serde_json::Value::from", "PerfValue::from"),
            # 偏离 5：上游 61471572 新拆的树排序枚举在本仓仍是共用的 SortOrder
            # （见 folder_tree 条目里的同名规则），本仓也没有 NumericDesc，
            # 用例里以 Numeric 顶替——只需要一个与前一阶段不同的选项值。
            (r"use crate::settings::\{FolderTreeSortOrder, Settings\};", "use crate::settings::SortOrder;"),
            (r"\bFolderTreeSortOrder\b", "SortOrder"),
            (r"SortOrder::NumericDesc", "SortOrder::Numeric"),
            # 偏离 6：ListingOptions 的取值入口 —— 上游读 Settings 的两个字段，
            # 本仓这两项归文件管理器会话，所以入口改成收参数。
            (
                r"pub fn from_settings\(settings: &Settings\) -> Self \{\s*Self \{\s*"
                r"sort_order: settings\.folder_tree_sort_order,\s*"
                r"show_hidden_files: settings\.show_hidden_files,\s*\}\s*\}",
                "pub fn new(sort_order: SortOrder, show_hidden_files: bool) -> Self {\n"
                "        Self {\n            sort_order,\n            show_hidden_files,\n        }\n    }",
            ),
            # 偏离 7：本仓按 rustfmt 排版，以下三处 perf 字段与测试辅助函数被并成单行。
            (r'\(\s*"dirs_returned",\s*PerfValue::from\(stats\.dirs_returned\),\s*\)', '("dirs_returned", PerfValue::from(stats.dirs_returned))'),
            (r'\(\s*"file_type_errors",\s*PerfValue::from\(stats\.file_type_errors\),\s*\)', '("file_type_errors", PerfValue::from(stats.file_type_errors))'),
            (r'fields\.push\(\(\s*"error_kind",\s*PerfValue::from\(format!\("\{\:\?\}", err\.kind\(\)\)\),\s*\)\);', 'fields.push(("error_kind", PerfValue::from(format!("{:?}", err.kind()))));'),
            (r"fn options\(\s*sort_order: SortOrder,\s*show_hidden_files: bool,\s*\) -> FolderPaneListingOptions \{", "fn options(sort_order: SortOrder, show_hidden_files: bool) -> FolderPaneListingOptions {"),
            (
                r"assert_eq!\(\s*state\.listing_options,\s*options\(SortOrder::(\w+), (true|false)\)\s*\);",
                r"assert_eq!(state.listing_options, options(SortOrder::\1, \2));",
            ),
            (
                r"let dirs =\s*scan_real_subfolders\(",
                "let dirs = scan_real_subfolders(",
            ),
            # 偏离 4：上游硬编码 Windows 路径的单测在非 Windows 下标记为 #[cfg(windows)]
            (r"#\[test\]\n(\s*)fn active_virtual_folder_maps_to_parent", r"#[cfg(windows)]\n#[test]\n\1fn active_virtual_folder_maps_to_parent"),
            (r"#\[test\]\n(\s*)fn sync_to_active_expands_minimum_ancestor_chain", r"#[cfg(windows)]\n#[test]\n\1fn sync_to_active_expands_minimum_ancestor_chain"),
            (r"#\[test\]\n(\s*)fn auto_branch_is_replaced_but_user_expansion_persists", r"#[cfg(windows)]\n#[test]\n\1fn auto_branch_is_replaced_but_user_expansion_persists"),
            (r"#\[test\]\n(\s*)fn cursor_nav_target_only_when_cursor_moved_off_active", r"#[cfg(windows)]\n#[test]\n\1fn cursor_nav_target_only_when_cursor_moved_off_active"),
            (r"#\[test\]\n(\s*)fn sort_change_preserves_expansion_cursor_and_visible_children_until_refresh", r"#[cfg(windows)]\n#[test]\n\1fn sort_change_preserves_expansion_cursor_and_visible_children_until_refresh"),
            (r"#\[test\]\n(\s*)fn collapse_auto_expanded_branch_hides_it_until_active_changes", r"#[cfg(windows)]\n#[test]\n\1fn collapse_auto_expanded_branch_hides_it_until_active_changes"),
            (r"#\[test\]\n(\s*)fn hidden_visibility_change_preserves_manual_expansion_and_cursor", r"#[cfg(windows)]\n#[test]\n\1fn hidden_visibility_change_preserves_manual_expansion_and_cursor"),
            (r"#\[test\]\n(\s*)fn refresh_failure_keeps_previous_children_and_marks_error", r"#[cfg(windows)]\n#[test]\n\1fn refresh_failure_keeps_previous_children_and_marks_error"),
            (r"#\[test\]\n(\s*)fn collapsed_loaded_branch_refreshes_with_current_options_when_reexpanded", r"#[cfg(windows)]\n#[test]\n\1fn collapsed_loaded_branch_refreshes_with_current_options_when_reexpanded"),
            (r"#\[test\]\n(\s*)fn successful_refresh_repairs_a_disappeared_cursor_without_opening_a_folder", r"#[cfg(windows)]\n#[test]\n\1fn successful_refresh_repairs_a_disappeared_cursor_without_opening_a_folder"),
            (r"#\[test\]\n(\s*)fn explicit_reload_still_resets_expansion_before_rebuilding_active_chain", r"#[cfg(windows)]\n#[test]\n\1fn explicit_reload_still_resets_expansion_before_rebuilding_active_chain"),
            (r"#\[test\]\n(\s*)fn keyboard_moves_visible_rows_and_enter_opens_cursor", r"#[cfg(windows)]\n#[test]\n\1fn keyboard_moves_visible_rows_and_enter_opens_cursor"),
        ],
        "local_strip": [
            # 本地新增的 available_drives 跨平台根路径适配函数
            (r"fn available_drives\(\) -> Vec<PathBuf> \{\n[\s\S]*?\n\}\n\n", ""),
            # 本地新增的 Unix 路径回归测试
            (r"\n\s*#\[cfg\(not\(windows\)\)\]\n\s*#\[test\]\n\s*fn unix_[\s\S]*?(?=\n\s*(?:#\[|$))", ""),
        ],
        "upstream_strip": [],
        "drop_lines": [
            "use crate::perf_sink::PerfValue;",
        ],
    },
    # 搜索查询语法与归一化：保留上游 API，NFKC 扩展明确登记。
    {
        "upstream": "src/search_query.rs",
        "local": "rust/wulfperl/src/search_query.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"let chars: Vec<char> = query.chars\(\).collect\(\);", "let folded = crate::search_norm::normalize_for_match(query);\nlet chars: Vec<char> = folded.chars().collect();"),
            (r"let needle = raw.to_lowercase\(\);", "let needle = raw.to_owned();"),
            (r"let hay_lower = hay.to_lowercase\(\);", "let hay_lower = crate::search_norm::normalize_for_match(hay);"),
            (r"let hay_lower = hay_so_far.to_lowercase\(\);", "let hay_lower = crate::search_norm::normalize_for_match(hay_so_far);"),
        ],
        "local_strip": [
            (r"\n\s*#\[test\]\n\s*fn parse_folds_width_before_tokenizing\(\)[\s\S]*?\n    \}\n", ""),
        ],
        "upstream_strip": [],
        "drop_lines": [],
    },
    {
        "upstream": "src/search_norm.rs",
        "local": "rust/wulfperl/src/search_norm.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            (r"s.to_lowercase\(\)", 'if s.is_ascii() { return s.to_ascii_lowercase(); } s.nfkc().collect::<String>().to_lowercase()'),
            (r"fn normalize_fullwidth_ascii_lowercases\(\) \{[\s\S]*?\n    \}", ""),
        ],
        "local_strip": [
            (r"fn normalize_folds_fullwidth_into_ascii\(\) \{[\s\S]*?\n    \}", ""),
            (r"\n\s*#\[test\]\n\s*fn normalize_folds_decomposed_into_composed_kana\(\) \{[\s\S]*?\n    \}", ""),
        ],
        "upstream_strip": [],
        "drop_lines": ["use unicode_normalization::UnicodeNormalization;"],
    },
    {
        "upstream": "src/margin_fit.rs",
        "local": "rust/wulfperl/src/margin_fit.rs",
        "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291",
        "upstream_normalize": [
            # 偏离 2: 上游测试用 egui::ColorImage 的结构体字面量（带 source_size: egui::vec2）。
            # 本仓替身 ColorImage 没有 source_size 字段（检测算法从不读它）⇒ 改成构造函数调用。
            (
                r"ColorImage \{\s*size: \[width, height\],\s*pixels,\s*"
                r"source_size: egui::vec2\(width as f32, height as f32\),\s*\}",
                "ColorImage::new([width, height], pixels)",
            ),
        ],
        "local_strip": [
            # 偏离 1: B3 替身模块（Color32/ColorImage 就地实现 + 几何类型转发 page_split）
            # 与它的别名 import。算法主体与上游逐字相同，只有类型来源变了。
            (r"pub mod egui_compat \{[\s\S]*?\nuse egui_compat as egui;\n\n", ""),
        ],
        "upstream_strip": [],
        "drop_lines": [],
    },
]

# mIV 1.686/1.694 changed FolderPaneState into a display-participation and
# cursor-scroll owner. Rossi's Flutter bridge drives a session-scoped tree and
# its snapshot DTO does not carry those lifecycle/scroll intents, so this file
# is tracked as a compatibility rewrite in the capability inventory instead
# of being treated as a line-for-line source port.
PORTS = [port for port in PORTS if port["upstream"] != "src/folder_pane.rs"]

# 原文件引用与构建期源码切片：函数体只存在于 vendor，不再维护第二份。
for port in PORTS:
    if port["upstream"] in {"src/filename_sort.rs", "src/auto_aspect.rs"}:
        port["binding"] = "path"
PORTS.append({
    "upstream": "src/path_key.rs", "local": "rust/wulfperl/src/path_key.rs",
    "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291", "upstream_normalize": [], "drop_lines": [],
    "local_strip": [(r"pub fn is_drive_or_share_root\(path: &Path\) -> bool \{[\s\S]*?\n\}\n", "")],
    "upstream_strip": [(r"pub fn is_drive_or_share_root\(path: &Path\) -> bool \{[\s\S]*?\n\}\n", "")],
})
SOURCE_SPECS = json.loads((REPO / "rust/wulfperl/upstream_sources.json").read_text(encoding="utf-8"))
generated_locals = {spec["local"] for spec in SOURCE_SPECS}
PORTS = [port for port in PORTS if port["local"] not in generated_locals]
PORTS.extend({**spec, "pinned_at": "08cca1eca184892f0256e5ec281d520c75941291", "binding": "generated"} for spec in SOURCE_SPECS)


def git(*args: str, text: bool = True):
    """在 vendor 检出里跑 git。"""
    result = subprocess.run(
        ["git", "-C", str(VENDOR), *args],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(
            f"git {' '.join(args)} 失败：{result.stderr.decode('utf-8', 'replace').strip()}"
        )
    if text:
        return result.stdout.decode("utf-8", "replace")
    return result.stdout


def show_at(rev: str, path: str) -> str | None:
    result = subprocess.run(
        ["git", "-C", str(VENDOR), "show", f"{rev}:{path}"],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        return None
    return result.stdout.decode("utf-8", "replace")


def normalize(text: str, port: dict, side: str) -> str:
    """把一侧的源码归一化成「可比形态」。

    side="upstream"：套 upstream_normalize，再套 upstream_strip（删掉刻意未搬的段）。
    side="local"：套 local_strip（删掉本地独有的段）。
    两侧都先丢掉 `drop_lines`（本地为可用性新增的 import 之类）。
    """
    if side == "local" and port["upstream"] == "src/folder_tree.rs":
        tests = (REPO / "rust/wulfperl/src/folder_tree/tests.rs").read_text(encoding="utf-8")
        text = text.replace(
            '#[cfg(test)]\n#[path = "folder_tree/tests.rs"]\nmod tests;',
            '#[cfg(test)]\nmod tests {\n' + tests + '\n}',
        )
    kept = [line for line in text.splitlines() if line.strip() not in port["drop_lines"]]
    text = "\n".join(kept)
    if side == "upstream":
        rules = port["upstream_normalize"] + port["upstream_strip"]
    else:
        rules = port["local_strip"]
    for pattern, repl in rules:
        text = re.sub(pattern, repl, text, flags=re.S)
    return text


def split_code_and_notes(text: str) -> tuple[list[str], list[str]]:
    """拆成「代码行」与「注释行」，各自比。

    分两份是因为两类差异的处理方式不同：代码差必须跟，注释差只提示
    （上游的日文注释常写清语义/理由，值得看一眼，但不是编译级信号）。
    行首缩进被 strip —— 缩进差异是噪声。
    """
    code, notes = [], []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("//"):
            notes.append(stripped)
        else:
            code.append(stripped)
    return code, notes


def squeeze(text: str) -> str:
    """压成「排版无关形态」。用来判定「两份代码只差排版」——
    那是噪声，不是语义偏离，不该报成「有偏离没登记」。

    压两样东西：

    1. **全部空白**。rustfmt 按可用宽度决定折不折行，本机与本 pin 的 rustfmt
       风格不总是同一版，同一个调用会被折成两种形状。
    2. **收尾逗号**。`f(x,)` 与 `f(x)` 在 Rust 里是同一份代码，但 rustfmt 只在
       「已折行」时保留它 —— 所以只压空白会残留 `,),` vs `)),` 这种假差异。
       （实测踩过：`stats()` 里 `("total_limit", PerfValue::from(..))` 一条
       被报成未登记偏离，其实是纯排版。）
    """
    return re.sub(r",(?=[)\]}])", "", re.sub(r"\s+", "", text))


def unified(a: list[str], b: list[str], a_label: str, b_label: str) -> list[str]:
    return [
        line
        for line in difflib.unified_diff(a, b, a_label, b_label, lineterm="", n=1)
        if not line.startswith(("---", "+++"))
    ]


def report_port(port: dict, show_raw_diff: bool, head: str) -> bool:
    """返回 True 表示「有需要人处理的东西」。"""
    upstream_path = port["upstream"]
    local_path = REPO / port["local"]
    pin = port["pinned_at"]
    dirty = False

    print(f"\n{'=' * 76}")
    print(f"上游 {upstream_path}")
    print(f"本地 {port['local']}")
    print(f"pin  {pin}  →  HEAD {head[:12]}")
    if port.get("items"):
        print(f"范围：源码切片 {', '.join(port['items'])}（不代表完整上游模块）")
    print("=" * 76)

    if not local_path.exists():
        print(f"  !! 本地文件不存在：{local_path}")
        return True

    # 1) 上游在这个文件上有没有新提交
    log = git("log", "--oneline", f"{pin}..{head}", "--", upstream_path).strip()
    if not log:
        print(f"  [OK] pin..HEAD 之间上游没有动过这个文件。")
    else:
        dirty = True
        print(f"  [!!] 上游动过这个文件，{len(log.splitlines())} 个提交：")
        for line in log.splitlines():
            print(f"       {line}")

    # 2) 上游 pin 版归一化后 vs 本地：用来发现「本地有未记录的偏离」
    pinned_src = show_at(pin, upstream_path)
    head_src = show_at(head, upstream_path)
    local_src = local_path.read_text(encoding="utf-8")

    if port.get("binding"):
        if port["binding"] == "path":
            expected = f'include!(concat!(env!("OUT_DIR"), "/{port["id"]}.rs"));'
        else:
            expected = f'include!(concat!(env!("OUT_DIR"), "/{port["id"]}.rs"));'
        if expected not in local_src or pinned_src is None or head_src is None:
            print("  [!!] 直接源码引用断开或上游文件缺失")
            return True
        print("  [OK] 直接引用上游源码；不保存本地函数体副本。请结合 Cargo 编译与契约测试复核。")
        return dirty

    if pinned_src is None or head_src is None:
        print(f"  !! 取不到上游内容（路径变了吗？）")
        return True

    try:
        base = normalize(pinned_src, port, "upstream")
        mine = normalize(local_src, port, "local")
    except ValueError as error:
        print(f"  !! 无法定位已登记源码切片：{error}")
        return True

    base_code, base_notes = split_code_and_notes(base)
    mine_code, mine_notes = split_code_and_notes(mine)

    code_delta = unified(base_code, mine_code, f"上游@{pin[:8]}(归一化)", "本地")
    if not code_delta:
        print(f"  [OK] pin 版归一化后与本地代码完全一致 —— 已知偏离清单是完整的。")
    elif squeeze("\n".join(base_code)) == squeeze("\n".join(mine_code)):
        # 只差 rustfmt 的折行与收尾逗号：压掉空白后是同一份代码。别报成「有偏离没登记」。
        print(
            f"  [OK] 与 pin 版只差 rustfmt 的排版（{len(code_delta)} 行），压掉空白与收尾逗号后完全一致。"
        )
    else:
        dirty = True
        print(f"  [!!] pin 版归一化后与本地仍有代码差异 —— 说明存在**未记录**的偏离，")
        print(f"       要么补进 PORTS.upstream_normalize，要么把它记进文档：")
        for line in code_delta[:40]:
            print(f"       {line}")
        if len(code_delta) > 40:
            print(f"       ...（还有 {len(code_delta) - 40} 行）")

    note_delta = unified(base_notes, mine_notes, "上游注释", "本地注释")
    if note_delta:
        print(f"  [--] 注释差异 {len(note_delta)} 行（本地溯源段属预期；若上游改了注释值得看一眼）：")
        for line in note_delta[:20]:
            print(f"       {line}")
        if len(note_delta) > 20:
            print(f"       ...（还有 {len(note_delta) - 20} 行）")

    # 3) 上游 pin → HEAD 到底改了什么（真正的升级材料）
    if log:
        head_norm = normalize(head_src, port, "upstream")
        up_code, _ = split_code_and_notes(head_norm)
        upstream_delta = unified(base_code, up_code, f"上游@{pin[:8]}", f"上游@{head[:8]}")
        if upstream_delta:
            print(f"\n  ── 上游这段时间对**代码**的改动（这就是要 apply 的东西）──")
            for line in upstream_delta:
                print(f"       {line}")
        else:
            print(f"\n  [OK] 上游只改了注释/文档，代码未变。")

        if show_raw_diff:
            print(f"\n  ── 上游原始 diff（--diff）──")
            raw = git("diff", f"{pin}..{head}", "--", upstream_path)
            for line in raw.splitlines():
                print(f"       {line}")

    # 4) 未搬走的那一段，上游有没有长出/删掉函数 —— 那可能是该搬的纯策略能力
    start = port.get("unported_section_start")
    if start and log:
        def fn_names(text: str) -> set[str]:
            section = text[text.find(start):] if start in text else ""
            return set(re.findall(r"\bfn\s+(\w+)", section))

        before, after = fn_names(pinned_src), fn_names(head_src)
        added, removed = sorted(after - before), sorted(before - after)
        if added or removed:
            print(f"\n  ── 本地**刻意未搬**的那一段，上游变了 ──")
            if added:
                print(f"       新增函数：{', '.join(added)}")
                print(f"       → 若是纯策略（不含 UI/egui 类型），考虑一并搬进本地")
            if removed:
                print(f"       移除函数：{', '.join(removed)}")
        else:
            print(f"\n  [OK] 未搬的那一段函数集合未变。")

    return dirty


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--diff", action="store_true", help="附上游原始 diff")
    parser.add_argument("--bump", metavar="REV", help="把 PORTS 里的 pinned_at 全部改成 REV")
    args = parser.parse_args()

    if not VENDOR.exists():
        print(f"找不到 vendor 检出：{VENDOR}", file=sys.stderr)
        print("（新机 clone 需要 --recursive；见 docs/adr/0007）", file=sys.stderr)
        return 2

    if args.bump:
        resolved = git("rev-parse", "--verify", f"{args.bump}^{{commit}}").strip()
        target = Path(__file__).resolve()
        text = target.read_text(encoding="utf-8")
        text = re.sub(
            r'("pinned_at":\s*")[0-9a-f]{7,40}(")',
            rf"\g<1>{resolved}\g<2>",
            text,
        )
        target.write_text(text, encoding="utf-8", newline="\n")
        print(f"已把 pinned_at 更新为 {resolved}（记得同时更新 docs/local-core-vendored-modules.md）")
        print("未修改能力台账 reviewed_at；该字段必须逐项完成来源/差异/验证复核后手动更新。")
        return 0

    head = git("rev-parse", "HEAD").strip()
    dirty = False
    for port in PORTS:
        dirty |= report_port(port, args.diff, head)
    dirty |= check_inventory(REPO, PORTS, head, git)

    print(f"\n{'=' * 76}")
    if dirty:
        print("结论：有东西需要人看（上游变了 / 或本地偏离没记全）。")
        print("源码同步后可 --bump 更新 PORTS；能力台账 reviewed_at 必须逐项人工复核后更新。")
        return 1
    print("结论：直接源码引用与登记移植检查通过，人工复核清单未发现上游变更。")
    print("这不证明未实现或兼容改写的链路与上游等价；验证缺口见复用审计台账。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
