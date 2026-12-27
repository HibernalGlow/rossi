# ROSIER 深度评估、依赖对齐与 Wulfperl/Rossi 符号映射

> 调研日期：2026-12-26  
> 上游对象：`https://github.com/nao1215/rosier` @ `8ff696f9ab24761576d13aa001ff5197d699ebb1`（`v0.23.0`，2026-12-27）  
> 目标落点：`vendor/rossi/rust/wulfperl`、`vendor/rossi/rust/src/api/`、`vendor/rossi/lib/reader/`  
> 策略口径：**只读上游基线（零改上游源码）+ 声明式白名单抽取（`rosier_sources.json`）+ 暂不移植视频播放器与 `libmpv` + 框架无关统一后端（兼容 Flutter / GPUI / NSH）**。

## 1. 上游基线与合规审计（Task 1.1）

| 维度 | 审计结果 |
| :--- | :--- |
| 仓库与提交 | `nao1215/rosier` @ `8ff696f9ab24761576d13aa001ff5197d699ebb1`（`v0.23.0`） |
| 许可证 | 主包 **MIT**；自带 `deny.toml` 每日 CI 校验，白名单仅允许 `MIT` / `Apache-2.0` / `BSD-2-Clause` / `BSD-3-Clause` / `ISC` / `Unicode-3.0` / `Zlib` / `BSL-1.0` / `CC0-1.0` / `0BSD` / `MPL-2.0` / `bzip2-1.0.6`，**零 GPL/LGPL/AGPL**，且 `allow-git = []` 全量来自 crates.io |
| Rust 工具链 | `rust-toolchain.toml` 锁定 `1.100.0`，`edition = "2024"`（与 `wulfperl` 同为 edition `2024`） |
| 分层约束 | `tests/architecture.rs` 使用 `archunit` 在每次 `cargo test` 强校验三层隔离：所有底层 `parts` 严禁依赖 `SCREEN`（14 组 `gpui` UI 文件）与 `ENTRY`（`main.rs`/`cli.rs`/`bench.rs`） |

## 2. 模块对比与取舍矩阵（Fushi 评估模式）

| 能力域 | ROSIER 上游模块 | 耦合分类 | Wulfperl / Rossi 现状 | 处置结论 |
| :--- | :--- | :--- | :--- | :--- |
| 超大目录并行索引与二次冷启 | `db.rs`（1656 行）、`db/scan.rs`（1143 行，`jwalk` + `rusqlite`）、`query.rs`、`by_path.rs` | **PURE**（零 `gpui`/零 `mpv`） | `file_tree.rs` / `folder_pane.rs` 同步或单线程扫描，无 20 万条目级索引库 | **P0 优先抽取** |
| 固实 7z / 多卷 RAR / TAR / PDF / EPUB 归档读 | `archive.rs`（1249）、`solid.rs`、`solid/sevenz.rs`、`solid/window.rs`、`rarset.rs`、`comic_info.rs`、`open_book.rs`、`book.rs`（2345） | **PURE**（`book.rs` 仅轻度 `mpv`） | `LocalSource` 仅支持 Folder / ZIP(CBZ) / 非固实 RAR(CBR)；明确拒绝 7z / PDF / 固实 RAR | **P0 优先抽取**（`book.rs` 配极薄 `mpv` stub） |
| 异步缩略图缓存与可取消队列 | `thumbcache.rs`（577）、`queue.rs`（296）、`thumb.rs`（2039） | **PURE**（`thumb.rs` 仅轻度 `mpv`） | `CatalogDb` + `api/local_thumbnail.rs` 为同步 FRB 调用，缺少取消令牌与队列抢占 | **P0 优先抽取** |
| 快速 PNG / TIFF 行解码与元数据 | `pngfast.rs`、`pngscale.rs`、`tiffrows.rs`、`crop.rs`、`orient.rs`、`icc.rs`、`meta.rs`、`ai_meta.rs` | **PURE** | `decode.rs` / `exif_orientation.rs` 已有基础解码，缺少快速 PNG 缩放与 ICC 解析 | **P1 按基准择优抽取** |
| 媒体探测 | `media.rs`（875） | 仅轻度 `mpv` | `media_formats.rs` / `page_order.rs` 仅按扩展名判断 | **P1 抽取（配 `mpv` stub）** |
| AVIF / JXL 静态图解码 | `heif.rs`、`jxl.rs` | 依赖 `mpv` / `jxl 0.8` | `wulfperl` 已有纯 Rust `jxl-rs-mt` + `dav1d`（`avif_native.rs`），且已过移动端构建验证 | **跳过（复用 `wulfperl` 现有解码器）** |
| 页加载许可调度与翻页预取策略 | `turn.rs`、`turns.rs` | **PURE** | `wulfperl` 已有 `FsPageLoadScheduler`（6 许可 / 2 高优）+ `prefetch_policy.rs` | **保留 `wulfperl` 主控，仅参考取消协同** |
| 文件操作、标签、收藏、独立库 | `library.rs`、`folder_colors/*`、`recent.rs`、`session.rs` | **PURE** | Rossi 文件管理器（`FileManagerState` / `api/file_ops.rs` / Skwir）为唯一真源 | **跳过（不建第二套真源）** |
| 视频播放器与 `libmpv` | `mpv.rs`、`mpv/helper.rs`、`video.rs`、`sphere.rs` | **GPUI / MPV** | 本期明确不移植视频播放器，由各端既有视频宿主接管 | **跳过（Out of Scope）** |
| GPUI 桌面 UI 与桌面系统依赖 | `SCREEN` 14 组文件、`x11rb`、`ashpd`、`turbojpeg-sys`、`core-foundation` | **GPUI** | 当前由 Rossi Flutter 承载，后续迁移 GPUI / NSH 时由统一后端支撑 | **跳过（Out of Scope）** |

## 3. 核心依赖版本对齐评估（Task 1.2）

抽取的纯 Rust 模块不引入 `rosier` 根包，仅需以下 crates.io 依赖；与 `vendor/rossi/rust/wulfperl/Cargo.toml` 现状对照如下：

| Crate | `rosier v0.23.0` | 当前 `wulfperl` | 许可证 | 对齐建议 |
| :--- | :--- | :--- | :--- | :--- |
| `zip` | `9.9` (`deflate-flate2-zlib-rs`) | `8.2.0` (`deflate`, `time`) | MIT | 建议随 `windcore` 统一评估升至 `9.x`，或先在适配层做薄接口隔离，避免双主版本并存 |
| `rusqlite` | `0.44.0` (`bundled`, `hooks`, `serialize`) | `0.43.0` (`bundled`) | MIT | 次版本接近，建议统一升至 `0.44.0`（同为 SQLite bundled，零 ABI 冲突） |
| `fast_image_resize` | `6.2.0` (`only_u8x4`) | `5` (`image`) | MIT / Apache-2.0 | 建议评估统一升至 `6.2.0`（或抽取层走 `wulfperl::fast_resize` 统一入口） |
| `jxl` | `0.8` | `0.7` | BSD-3-Clause | **不抽取 `rosier/src/jxl.rs`**，继续沿用 `wulfperl` 现有 `jxl 0.7`（后续单独升级） |
| `jwalk` | `0.9.0` | 无 | MIT | **新增**（纯 Rust 并行目录遍历，桌面/移动端通用） |
| `rars` | `0.13.4` (`parallel`, `cjk-names`) | 无（现有 C++ `unrar 0.5.8`） | MIT / Apache-2.0 | **新增可选 feature**，用于固实 RAR 并行读取，同时保留既有 `unrar` 回退 |
| `sevenz-rust2` / `lzma-rust2` | `0.28` / `0.26` | 无 | Apache-2.0 | **新增**（纯 Rust 7z/CB7 与固实窗口随机读，Android/iOS 无 C 依赖） |
| `hayro` / `hayro-jpeg2000` | `0.10` / `0.6` | 无 | Apache-2.0 / MIT | **新增**（纯 Rust PDF 渲染，替代原 `UnknownFormat("pdf")`） |
| `tar` / `chardetng` / `encoding_rs` | `0.4.47` / `1` / `0.8` | 无 | MIT / Apache-2.0 | **新增**（CBT 归档与非 UTF-8 归档条目名解码） |

## 4. 源码符号映射表（Task 1.3，逐一核实自当前源码）

### 4.1 Source Identity 与文件管理器协作

| 契约概念 | `wulfperl` 现有符号 | FRB 桥接符号 (`vendor/rossi/rust/src/api/`) | Dart Reader 符号 (`vendor/rossi/lib/reader/`) | 缺口 / 演进点 |
| :--- | :--- | :--- | :--- | :--- |
| 目录 / 文件来源真源 | `file_manager::FileManagerState`、`FileManagerEntry`、`file_tree::FileTreeNode`、`folder_pane::FolderPaneState` | `api/file_manager.rs`: `FILE_MANAGER_SESSIONS`、`FILE_MANAGER_PANES`、`snapshot_for` | `FileManagerSurface`（驱动导航与文件操作） | 需把 `FileManagerState` 变更事件（重命名/移动/删除）广播至 ROSIER 缓存失效入口 |
| 已打开阅读来源 | `lib.rs`: `LocalSource`、`SourceKind::{Folder, Zip, Rar, MediaFile}` | `api/local.rs`: `SESSIONS`、`open_local_source`、`LocalSourceInfo`、`LocalSourceKind` | `page_source.dart`: `PageSource`、`local_page_source.dart`: `LocalPageSource` | `SourceKind` 需扩展 `SevenZ` / `Tar` / `Pdf` / `Epub`（或经统一 `MediaSource` 路由），并保留 Android SAF URI 适配位 |
| 页定位与页身份 | `lib.rs`: `PageEntry { name, size, locator }`、`Locator::{FolderPath, ZipIndex, ZipOffset, RarEntryName, MediaFile}` | `api/local.rs`: `local_source_pages` -> `LocalPageInfo { index, name, size }` | `page_source.dart`: `PageRef { index, name, size }`、`RasterTargetRef { path, index }` | 新增固实 7z / PDF / EPUB 成员 `Locator`；保持 `(source_identity, page_index)` 跨 CPU/GPU/未来 GPUI 壳一致 |

### 4.2 异步加载、预取与取消事件

| 契约概念 | `wulfperl` 现有符号 | FRB 桥接符号 | Dart Reader 符号 | 缺口 / 演进点 |
| :--- | :--- | :--- | :--- | :--- |
| 页加载并发许可与取消 | `page_load_scheduler.rs`: `FsPageLoadScheduler`、`FsPageLoadTicket`、`FsPageLoadWaiter::acquire_cancellable`、`FsPageLoadPriority`、`FsPageLoadContract::{Sequential, LatestSeek}` | `api/local.rs`: `FS_PAGE_LOAD`、`local_page_pixels`、`LocalPageLoadPriority`、`LocalPageLoadContract`、`local_page_load_stats` | `page_source.dart`: `PageLoadIntent::{interactive, seek, prefetch}`、`LocalPageSource.load` | `ticket.cancel_token()` 已存在，需透传给 ROSIER 抽取的目录扫描/归档解压/缩略图任务，实现中途取消 |
| 邻页预取判决与调度 | `prefetch_policy.rs`: `decide_prefetch_allowed`、`interleaved_prefetch_positions` | `api/local.rs`: `local_prefetch_decision`、`local_prefetch_targets` | `neighbor_page_prefetch.dart`: `NeighborPagePrefetch`（监听 `GpuPresentController.isPresenting`） | 保留现有判决与事件驱动模型，由 ROSIER 后端承接后台归档窗口预热与内存压力回收 |
| 目录递归搜索取消 | `file_manager` 搜索句柄（`AtomicBool`） | `api/file_manager.rs`: `FILE_MANAGER_SEARCHES`（`FileManagerSearchHandle`） | 文件管理器搜索栏 | 复用同一「每次目录切换替换/触发取消令牌」模式驱动 ROSIER 异步索引 |
| 缩略图异步与取消 | `catalog.rs`: `CatalogDb`、`thumbnail_pipeline.rs`: `get_or_create_thumbnail`、`get_or_create_file_manager_thumbnail` | `api/local_thumbnail.rs`: `get_local_thumbnail`、`get_file_manager_entry_thumbnail` | 文件管理器缩略图网格 | **当前 `local_thumbnail.rs` 为同步 `#[frb]` 函数且无取消令牌**；接入 ROSIER `thumbcache`/`queue` 时改为 `async` + 可取消队列 |

### 4.3 缓存键与分类错误模型

| 契约概念 | `wulfperl` 现有符号 | FRB 桥接符号 | Dart Reader 符号 | 缺口 / 演进点 |
| :--- | :--- | :--- | :--- | :--- |
| 打开来源拒绝分类 | `lib.rs`: `UnsupportedSource::{UnknownFormat, RarSolid, RarNestedArchive, RarEncrypted}` | `api/local.rs`: `LocalRejectionKind::{UnknownFormat, RarSolid, RarNestedArchive, RarEncrypted, NotFound, Io}`、`classify_open_error` | `page_source.dart`: `PageSourceRejectionKind`（含 `empty`） | **缺口**：需补充 `PermissionDenied`、`CorruptArchive`、`Cancelled`、`ResourceExhausted`，避免全部退化为 `Io` |
| 单页解码失败分类 | `decode.rs`: `ShellOnlyFormat` | `api/local.rs`: `LocalDecodeFailureKind::{ShellOnlyFormat, DecodeFailed, Cancelled}` | `page_source.dart`: `PageLoadFailureKind::{shellOnlyFormat, decodeFailed, cancelled}` | 补充视频页 `Unsupported`（本期不移植视频播放器）与损坏成员隔离，保证 UI 可跳过坏条目继续浏览 |
| 缓存键构成与失效 | `catalog.rs`（`{sha256}.db`）、`local_page_source.dart`: `localTranslationCacheScope`（`local\|<path>\|<pageCount>`） | `api/local_thumbnail.rs`（仅传 `cache_dir` / `book_path` / `entry_name` / `max_long_side`） | `TranslationScopeBearing` | 需在统一缓存键中补齐 **source identity + 成员/页 identity + 文件元数据(size/mtime) + 解码参数 + 后端版本**，并接入文件操作失效钩子 |
