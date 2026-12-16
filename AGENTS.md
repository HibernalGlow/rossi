# Rossi — Agent 开发指南

> 本文档面向 AI 编程助手。若你第一次接触本项目，请先阅读本文件再修改代码。项目的主要注释、文档与发布日志均为中文，因此本文档也使用中文撰写。
>
> 当你在 **Venire** monorepo 中通过 `vendor/rossi` 子模块开发时，同时遵守仓库根目录的 [`../../AGENTS.md`](../../AGENTS.md) 与 `.agents/skills/venire-dev/SKILL.md`（包括 `venire` 分支隔离与「先子后主」提交规则）。

---

## 1. 项目概述

**Rossi**（包名 `zephyr`，独立仓库 `HibernalGlow/rossi`，`venire` 分支作为 `vendor/rossi` 挂载于 Venire）是一个使用 **Flutter + Rust** 开发的跨平台漫画与本地媒体阅读器。它在 **Breeze** 上游插件/网络阅读框架基础上，深度集成了 `mImageViewer` 本地阅读内核、零拷贝 GPU 呈现、漫画 OCR 擦字翻译、桌面端泳道（Swimlane）与文件管理工作台，并复用 Venire 共享设计系统与播放器。

### 1.1 核心定位

- **双源阅读**：同时支持**第三方图源插件**（`Dart → Flutter Rust Bridge → Rust → QuickJS`）与**本地归档/散图直读**（`wulfperl` 支持文件夹 / CBZ / ZIP / CBR / 7z 等，免解压直读）。
- **默认内置插件**：Bika、禁漫等默认示例插件在 `rust/breeze-core/build.rs` 编译期从 CDN 下载（产物在 `rust/breeze-core/assets/`，已 gitignore）并打包进二进制。
- **跨平台范围**：主力覆盖 **macOS / Windows / Android**（P1），**Linux / iOS** 为 P2，**HarmonyOS NEXT（OHOS）** 不在当前维护范围（见 §14）。

### 1.2 主要模块与依赖关系

- **Dart/Flutter 应用**：`lib/`（含 Breeze 上游基础页面与 Rossi 独有的 `workspace/`、`reader/`、`video/`、`gpu/`、`ui/`、`provider/` 等）。
- **Rust FFI 门面**：`rust/`（workspace 根包，crate 名 `windcore`，通过 FRB 暴露 API 给 Dart）。
- **纯 Rust 本地核心（`mImageViewer` 派生）**：
  - `rust/wulfperl/`：散图文件夹 / CBZ / CBR（`unrar-patched`）/ JXL（默认 `jxl-rs-mt`）/ AVIF（`dav1d`）/ 缩略图 / 文件浏览与纯策略。
  - `rust/gpu_present/`：Windows DXGI 共享纹理呈现器（`rossi_gpu_present.dll`）；macOS 零拷贝 Metal 呈现桥接位于 `macos/` 与 `script/build_macos_gpu_present.sh`。
  - `rust/ocr_core/`（`rossi_ocr_core`）：漫画 OCR 检测/识别/聚块/LaMa 擦字流水线（ADR-0018，仅桌面端）。
  - `rust/operation_binding_core/`：统一键盘/鼠标/手柄/触屏/区域手势操作绑定引擎（ADR-0015）。
  - `rust/rossi_cli/`：Rossi 命令行工具。
- **Breeze 上游内核**：
  - `rust/breeze-core/`：纯 Rust 内核（SQLite schema/repos、QuickJS 插件运行时、解码、压缩、路径等，无 FRB）。
  - `rust/breeze-server/`：单用户无鉴权 HTTP/WebSocket 后端服务（**上游已暂停推进**，仓库保留代码暂不迭代）。
  - `rust/rquickjs_playground/`：QuickJS 运行时封装（独立子 crate，不在 workspace 内）。
- **Venire 共享包与 Rust 内核**（`venire` 分支）：
  - Dart 侧通过 `pubspec.yaml` 的 `dependency_overrides` 挂载 `../../flutter/packages/venire_*`（`venire_design_system`、`venire_shapes`、`venire_bento_detail`、`venire_side_detail`、`venire_settings_kit`、`venire_window_chrome`、`venire_widget_grid`、`venire_widget_board`、`venire_media_player`、`venire_contracts`、`venire_assets`、`venire_shared_download`、`venire_diagnostics`）。
  - Rust 侧 `windcore` 链接 `../../core/freya_core` 与 `../../core/venire_sync_core`。

---

## 2. 技术栈

### 2.1 Flutter / Dart

- **Flutter 版本**：`3.50.3`（由 `.fvmrc` 锁定，建议使用 FVM / Puro）。
- **Dart SDK**：`^3.13.0`（见 `pubspec.yaml`）。
- **应用包名**：`zephyr`（版本号独立于上游 Breeze，见 `pubspec.yaml` 注释）。
- **UI 体系**：Material 3 Expressive（`material_3_expressive`、`material_new_shapes`）+ Venire 共享设计系统（`venire_design_system`、`venire_shapes`、`venire_bento_detail`、`venire_side_detail`、`venire_settings_kit`、`venire_window_chrome`、`multi_split_view`、`scroll_spy`、`plat`）。

### 2.2 Rust

- **workspace 布局**：`rust/Cargo.toml` 既是 `windcore` 的包清单，也是 workspace 根：
  - `members = ["breeze-core", "breeze-server", "operation_binding_core", "wulfperl", "gpu_present", "ocr_core", "rossi_cli"]`
  - `exclude = ["rquickjs_playground", "lmdb_vl32"]`
  - `default-members = ["."]`（默认 `cargo build` / `cargo test` 只构建 `windcore`，满足 `flutter_rust_bridge.yaml`、`hook/build.dart` 与 native-assets 对 `rust/` 根包的定位）。
- **Rust edition**：2024。
- **Rust 工具链**：由 `rust/rust-toolchain.toml` 固定为 **1.96.1**，不要假设跟随系统 stable。
- **Flutter Rust Bridge**：`2.13.0`（Rust 侧 `=2.13.0` 与 Dart 侧 `2.13.0` 精确锁定同版）。
- **ONNX Runtime（`ort`）**：按目标平台互斥拆分为 Apple（`coreml`）、Windows（`directml`）与 Linux/Android（无加速器 EP）三段；修改特征集需保持 `rust/Cargo.toml` 与 `rust/ocr_core/Cargo.toml` 逐字一致。

### 2.3 状态管理与路由

- **状态管理**：`flutter_bloc` + `bloc` + `bloc_concurrency`（Breeze 上游模块及阅读器/书架等），以及 `flutter_riverpod` + `riverpod_annotation`（Rossi 工作台、设置、共享桥接等）。
- **路由**：`auto_route`，页面使用 `@RoutePage()` 注解。

### 2.4 数据持久化、网络与媒体

- **本地数据库**：SQLite。建表/迁移、事务与全部业务 SQL 都在 `rust/breeze-core/src/db/`（`schema.rs`、`sql.rs`、`row.rs`、`repos/`），经 `rust/src/api/database.rs` 暴露为 FRB；Dart 侧 `lib/database/` 为薄包装。支持从旧 ObjectBox LMDB（`lmdb_vl32` / `obx_reader.rs`）只读迁移。
- **HTTP 客户端**：Rust `reqwest`（经 FRB 暴露为 `HttpClient` / Dart `WindHttp`）。
- **图像解码与呈现**：`wulfperl` + `windcore` 原生解码（JXL/AVIF/WebP/PNG/JPEG/动图），桌面端支持 Metal / DXGI 零拷贝呈现；常规缩放预览使用 `photo_view`。
- **视频播放**：`media_kit` + `venire_media_player`（ADR-0016）。
- **后台下载与同步**：自研下载队列（`lib/service/download/`）+ `venire_shared_download`；WebDAV / S3 同步（`reqwest_dav` / `minio` / `venire-sync-core`）。

### 2.5 监控与异常上报

- **Sentry**：`sentry_flutter`（Release 构建通过 `--dart-define=sentry_dsn=...` 启用）。

---

## 3. 仓库结构

```text
.
├── lib/
│   ├── main.dart               # 应用入口
│   ├── main_ui_demo.dart       # UI 组件与交互预览入口
│   ├── config/                 # 全局配置、路由（router/）、运行模式
│   ├── cubit/                  # 全局轻量 Cubit
│   ├── database/               # SQLite 门面与 Repository 薄包装
│   ├── debug/                  # 调试页面
│   ├── gpu/                    # 桌面端 GPU 纹理呈现适配
│   ├── i18n/                   # slang 国际化（`*.i18n.json` → `strings*.g.dart`）
│   ├── icons/                  # 自绘矢量图标（glyph.dart）
│   ├── model/                  # 通用业务模型
│   ├── network/                # 网络层、插件调用、WebDAV/S3 同步
│   ├── object_box/             # 统一 JSON 数据模型（json_serializable）
│   ├── page/                   # 页面/Feature 集合
│   ├── parts/                  # 拆分出来的局部 part 模块
│   ├── platform/               # 平台能力适配
│   ├── plugin/                 # 插件注册与服务
│   ├── provider/               # Riverpod Providers
│   ├── reader/                 # 阅读器核心与渲染控制
│   ├── service/                # 下载队列、搜索订阅等后台服务
│   ├── src/rust/               # FRB 生成的 Dart FFI 绑定
│   ├── type/                   # 通用枚举与类型工具
│   ├── ui/                     # Rossi 主题（ui/theme/）与视觉基础
│   ├── util/                   # 工具类、存储路径、桌面端适配
│   ├── video/                  # 视频播放页与控制器（对接 venire_media_player）
│   ├── widgets/                # 通用 UI 组件
│   └── workspace/              # 桌面端工作台、泳道（swimlane）、文件管理器与 Bento 卡片
├── rust/
│   ├── Cargo.toml              # workspace 根 + windcore 包清单
│   ├── rust-toolchain.toml     # 固定 Rust 1.96.1 与各平台 target
│   ├── src/                    # windcore（api/ 对外 FRB 接口 + frb_generated.rs）
│   ├── breeze-core/            # 纯 Rust 上游内核（db/qjs/decode/compressed/memory/paths）
│   ├── breeze-server/          # 单用户 HTTP/WebSocket 服务（暂停推进）
│   ├── wulfperl/               # 本地漫画核心（mImageViewer 派生）
│   ├── gpu_present/            # Windows DXGI 呈现器
│   ├── ocr_core/               # OCR 检测/识别/擦字流水线
│   ├── operation_binding_core/ # 统一操作绑定引擎
│   ├── rossi_cli/              # CLI 工具
│   ├── rquickjs_playground/    # QuickJS 宿主运行时封装（独立子 crate）
│   └── lmdb_vl32/              # 旧 ObjectBox LMDB 只读导入（独立子 crate）
├── packages/                   # 本地内嵌插件（coreml_upscale、flutter_ray_menu、ncnn_ohos）
├── third_party/                # 第三方本地补丁（desktop_webview_linux、ohos_stubs 等）
├── vendor/                     # 上游或子包（mimageviewer、plat、scroll_spy）
├── script/                     # build / codegen / android / lint / models / 上游同步与检查脚本
├── hook/build.dart             # Dart Native Asset 构建钩子
├── android/ ios/ macos/ linux/ windows/  # 各平台原生工程
├── test/                       # 单元/widget 测试（`flutter test`）
├── integration_test/           # 集成测试
└── docs/                       # 设计文档、ADR（docs/adr/0001..0025）、同步与验收记录
```

### 3.1 生成文件位置

以下文件由工具生成，**请勿手动修改**：

- **slang**：`lib/i18n/strings*.g.dart`（输入 `lib/i18n/*.i18n.json`，配置 `slang.yaml`）
- **flutter_rust_bridge**：`lib/src/rust/frb_generated*.dart`、`lib/src/rust/api/*.dart`、`rust/src/frb_generated.rs`
- **auto_route**：`lib/config/router/router.gr.dart`
- **freezed / json_serializable / riverpod_generator**：各目录下的 `*.freezed.dart`、`*.g.dart`

---

## 4. 环境准备与构建缓存

- **Flutter SDK**：`3.50.3`（`.fvmrc`）；在 Venire 中优先通过 Venire 根 `Taskfile.yml`（`task pub`、`task dev:rossi`）执行。
- **Rust Toolchain**：`1.96.1`（`rust/rust-toolchain.toml`）；在 macOS / Venire 环境下共享 Rust target 缓存 `/Volumes/BOX/rossi-target`（从 `rust/target` 链接）。
- **Gradle 缓存**：保持在本地 APFS `~/.gradle/caches`，不要放到 `/Volumes/BOX`。
- **LLVM / Clang / Java 21 / Android NDK**：`rquickjs`、`bindgen` 与 Android 编译必需；确保 `JAVA_HOME`、`ANDROID_NDK_HOME`、`LIBCLANG_PATH` 配置正确。
- **禁止裸 `dart run` 跑 SDK 命令**：如 `slang` 必须走 `flutter pub run slang` 或 `dart ./script/codegen/code_generate.dart`。

---

## 5. 代码生成、运行与构建

### 5.1 代码生成（唯一入口）

修改 `lib/i18n/*.i18n.json`、`@RoutePage()`、`freezed` / `json_serializable` / `riverpod` 注解或 `rust/src/api/` FRB 导出后，**必须**运行统一脚本：

```bash
dart ./script/codegen/code_generate.dart
```

脚本按顺序执行：`flutter pub run slang` → `flutter pub run build_runner build --delete-conflicting-outputs` → `flutter_rust_bridge_codegen generate` → `dart format ./lib/` + `cargo fmt`。

### 5.2 本地运行

```bash
# 在 Venire 根目录启动 Rossi（推荐）
task dev:rossi

# 或在 vendor/rossi 目录直接调试运行
flutter run
```

### 5.3 平台构建与原生脚本

- **macOS GPU 呈现器**：`./script/build_macos_gpu_present.sh`（修改 `macos/` 或 `gpu_present` 相关呈现代码时使用）。
- **Android APK**：`dart ./script/build/build_apk.dart`（无参 Release 分 ABI，带参数快速 Debug）；Android RealSR 使用 waifu2x CLI 方案（`script/android/prepare_android_waifu2x_deps.py` → `build_ncnn_static_android.py` → `build_waifu2x_cli_android.py`）。
- **Windows**：`dart ./script/build/build_windows.dart`（Inno Setup 7，`windows-installer/breeze.iss`）。
- **Linux**：`dart ./script/build/build_linux_flatpak.dart` / `build_linux_deb.dart`（P2）。
- **iOS**：`flutter build ios --release --no-codesign`（P2；iOS 模拟器构建由 `hook/build.dart` 自动注入 `--target=aarch64-apple-ios-simulator`）。
- **OHOS / `breeze-server`**：OHOS 构建说明见 `docs/ohos_build.md`（当前不维护，见 §14）；`breeze-server` 已暂停推进，详情见 `rust/breeze-server/README.md`。

---

## 6. 代码风格与约定

- **编码与换行**：遵循 `.editorconfig`（UTF-8、LF 换行、保留末尾空行、去除行尾空格）与 `.gitattributes`；`pre-commit` 会对暂存文本执行 `git add --renormalize`。
- **单文件行数上限**：遵循 Venire/Rossi 拆分规范，自有源码控制在 `<= 1000` 物理行以内（见 `docs/split-1000-lines-acceptance.md`）。
- **Dart 规范**：`analysis_options.yaml` 继承 `package:flutter_lints/flutter.yaml`；导入一律使用 `package:zephyr/...`，禁止相对导入（`script/lint/check_relative_imports.py` 可检查）。
- **状态模型**：`Bloc` 状态使用 `freezed`（`equatable` 已移除）；Riverpod Provider 使用 `riverpod_annotation`。
- **Rust 规范**：edition 2024，`cargo fmt` 格式化；`rust/rust-toolchain.toml` 固定 1.96.1，勿随意升级。
- **UI 检查脚本**：可按需运行 `script/check_adaptive_switch_tint.py`、`script/check_setting_group_style.py`、`script/scan_material_icons.py`、`script/check_download_gate.py`。

---

## 7. 测试与验收策略

- **Flutter 单元/Widget 测试**：`flutter test`（覆盖下载、同步、搜索、阅读器、工作台/泳道、MD3E 与 EnergyUI 预览等）。
- **Rust 测试**：在 `rust/` 下按 crate 运行（注意 `default-members = ["."]`）：
  - `cargo test`（测试 `windcore`）
  - `cargo test -p wulfperl`
  - `cargo test -p rossi_ocr_core`
  - `cargo test -p operation_binding_core`
  - `cargo test -p breeze-core`
  - `cargo test -p breeze-server`（如有改动）
  - 独立子 crate 按需：`cargo test --manifest-path rquickjs_playground/Cargo.toml`
- **Vendored 模块同步检查**：`python3 script/sync_vendored_modules.py` 与 `python3 script/audit_wulfperl_inputs.py`。
- **集成测试**：`integration_test/`。

---

## 8. CI/CD 与发布

- `.github/workflows/push-build.yml`、`release.yml`、`ohos-build.yml` 等源自上游流水线；Rossi 版本线在 `pubspec.yaml` 中独立维护（`versionCode` 必须单调递增，避免 Android 判降级）。
- `android/key.properties` 与 `android/Breeze-key.keystore` 使用 `git-crypt` 加密，未解密前勿直接修改。

---

## 9. 安全与注意事项

- **TLS 校验**：插件兼容部分自签名源时可能关闭证书校验，修改相关策略前需评估影响。
- **QuickJS 插件沙箱**：插件可发起网络请求与受控文件操作，新增宿主 API 时注意权限边界。
- **漫画翻译（OCR）**：仅支持 Windows / Linux / macOS（ADR-0018），移动端无加速器 EP 支撑，不渲染入口。

---

## 10. 常见修改入口

| 修改场景 | 关键路径 |
| :--- | :--- |
| 桌面工作台 / 泳道 / 文件管理器 / Bento 卡片 | `lib/workspace/`、`lib/provider/`、`lib/ui/theme/` |
| 阅读器 / 本地直读 / 呈现管线 | `lib/reader/`、`lib/page/comic_read/`、`lib/gpu/`、`rust/wulfperl/`、`rust/gpu_present/` |
| 视频播放（`media_kit` / `venire_media_player`） | `lib/video/`、`../../flutter/packages/venire_media_player/` |
| OCR 检测 / 识别 / 擦字 / 漫画翻译 | `rust/ocr_core/`、`rust/src/api/ocr.rs`、`lib/reader/`、`docs/adr/0018-ocr-translation-completed-page.md` |
| 操作绑定（键盘 / 鼠标 / 手柄 / 手势） | `rust/operation_binding_core/`、`rust/src/api/operation_binding.rs` |
| 新增页面 / 路由 | `lib/page/`、`lib/config/router/router.dart`，随后运行 `code_generate.dart`（§5.1） |
| 新增数据源 / 插件运行时 | `lib/network/http/plugin/`、`rust/breeze-core/src/qjs/`、`rust/src/api/qjs.rs` |
| 修改数据库表结构 / Repository | `rust/breeze-core/src/db/schema_v3.sql`、`schema.rs`、`repos/`、`row.rs`、`lib/object_box/model.dart`、`rust/src/api/database.rs` |
| 修改全局设置 / Venire 共享设置 | `lib/config/global/`、`lib/page/setting/`、`../../flutter/packages/venire_settings_kit/` |
| 修改国际化文案 | `lib/i18n/*.i18n.json`，随后运行 `code_generate.dart`（§5.1） |
| 修改 Rust FFI 接口 | `rust/src/api/`，随后运行 `code_generate.dart`（§5.1） |
| 超分（CoreML / RealSR / Android waifu2x CLI） | `packages/coreml_upscale/`、`lib/page/setting/real_sr/`、`script/android/` |
| 数据备份与同步（WebDAV / S3 / Freya） | `lib/page/setting/data_backup/`、`lib/network/sync/`、`rust/breeze-core/src/webdav/`、`../../core/venire_sync_core/` |

---

## 11. 延伸阅读

- **Venire 根规则与架构**：`../../AGENTS.md`、`../../docs/`
- **Rossi 架构决策记录（ADR）**：`docs/adr/0001` ~ `0025`
- **本地核心与 mImageViewer 复用**：`docs/v0.1-local-core.md`、`docs/local-core-vendored-modules.md`、`docs/mimageviewer-reuse-audit.md`
- **Breeze 上游同步登记**：`docs/upstream-sync.md`
- **Flutter Rust Bridge 文档**：<https://cjycode.com/flutter_rust_bridge/>

---

## 12. 版本控制规约

- 使用普通 `git` 进行状态检查、差异查看、分支管理、提交及历史整理；提交范围遵循仓库级 Agent 规则。
- 工作区可能有其他 agent 的并行改动，保留其未提交内容与分支；只处理本次任务相关改动。
- 同步上游时保留真实 merge commit 与上游父节点，并在 `docs/upstream-sync.md` 登记集成范围和验证结果。
- 改写已推送、已审阅、共享或归属不明确的历史前，先征得用户同意。
- 推送和创建 PR 仅在用户要求时执行。
- 提交信息与 PR 描述简洁说明改动、原因及重要取舍；同一文件的无关改动按 hunk 分开，测试随对应功能提交。
- 执行 Breeze 上游同步前，必须先阅读 `.agents/skills/breeze-upstream-sync/SKILL.md`；重叠功能按行为迁移到上游实现，并保留和接回 Rossi 独有行为，不得按整文件选边造成能力回退。

## 13. 上游优先（重叠功能的取舍口径）

本仓的 Breeze 与 mImageViewer 重叠功能以上游可用实现为正本，不维护同功能平行实现。判据是功能目标，不是文件名或数据结构；Rossi 额外行为通过薄适配或已登记扩展点接回，并在 `docs/upstream-sync.md` 记录差异和测试。上游实现依赖本仓缺少的能力、无法在目标平台编译或没有生产消费者时，保留 Rossi 实现并说明原因。详细决策见 `docs/adr/0023-upstream-implementation-first-for-overlap.md`。

- 优先上游不代表允许缩减能力；每项独有行为都要接入真实生产入口并由回归测试覆盖。
- 同步前按用户可见行为核对共同基线、Rossi 现状和上游变化，不因同路径冲突整文件选边。
- `folder_tree` 导航层、文件夹代表图顺序、`file_ops` 三份的已定例外见 `docs/local-core-vendored-modules.md` §2.1 / §8。
- mImageViewer Rust 来源差异登记于 `script/sync_vendored_modules.py` 的 `PORTS`；Breeze Dart 侧差异登记于 `docs/upstream-sync.md`。

## 14. 平台维护优先级

- OHOS 专属依赖的升级、兼容维护和上游同步不属于当前必须维护范围，也不作为本轮 Breeze 合并的阻塞门槛。共享代码变更若影响 OHOS，应如实记录未验证状态，不额外承诺 OHOS 适配。
- Linux 与 iOS 平台支持列为 **P2**。先完成核心功能与 P1 平台的迁移、构建和回归验证，再处理 Linux / iOS 专属问题。本地环境不可用时记录未验证项，不阻塞核心合并。
