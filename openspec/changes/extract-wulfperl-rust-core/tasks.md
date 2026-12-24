# Tasks

## 1. 建立可追溯的 Wulfperl 基线

- [x] 1.1 核对 Rossi 当前 mImageViewer gitlink、`docs/upstream-sync.md` 与原始上游远端 refs，选定实际来源 commit 并记录其 SHA；验证记录与 Rossi 锁定源码一致。
- [x] 1.2 在 Rossi 同级创建 Wulfperl 独立 Git 仓库和 Cargo workspace，建立项目级 OpenSpec 与 `rust-core-distribution` 核心规格；运行 `openspec validate --specs --strict` 和 `cargo metadata --no-deps`。
- [x] 1.3 从确认的上游基线提取 `local-adjust-core`、`unrar-patched` 及许可证、补丁记录，创建逐路径 provenance 清单；运行两个 crate 的单元测试与许可证/来源清单检查。

## 2. 搬迁其余 Rust 构建输入

- [x] 2.1 从 Rossi Cargo manifests、`upstream_sources.json`、Rust `#[path]`、build scripts、模型引用和测试夹具建立完整输入盘点，清单按类型标注 owner、来源 commit、提取/适配方式和验证命令；盘点脚本在 Rossi CI 可运行。
- [x] 2.2 将 `upstream_sources.json` 声明的源文件选择与生成逻辑迁为 Wulfperl 可独立构建的源码/生成机制，保持 Rossi 现有兼容适配差异并加入映射一致性测试；在不检出 mImageViewer 的 Wulfperl checkout 中运行相关 Rust 测试。
- [x] 2.3 将 Rossi 通过 `#[path]` 编译的 mImageViewer 纯逻辑文件纳入 Wulfperl crate 或稳定导出接口，清除 Rossi 源码中的上游相对路径；运行 `cargo test -p wulfperl` 及源码映射门禁。
- [x] 2.4 将 RAR 多分卷回归夹具及构建期读取输入迁入 Wulfperl 测试资源，验证 fixture 可用时回归测试实际运行，缺失时不再被静默跳过。
- [ ] 2.5 将大模型输入改为固定 revision/URL 与 SHA-256 校验的获取流程，确保仓库不收录 Git LFS 指针伪装模型；运行模型清单校验和下载器单元测试。

## 3. Rossi 切换至 Wulfperl

- [x] 3.1 将 `local_core` 的路径 crate 依赖与源码生成改为固定 Wulfperl Git revision，并提供仅用于本地联调的 Cargo 覆盖说明；在清洁 Rossi checkout 运行 `cargo metadata`。
- [x] 3.2 移除 Rossi Rust build/test 对 `vendor/mimageviewer` 路径的读取，将 mImageViewer 初始化从 Rust 核心测试前置条件中解除；扫描 Rossi Rust、脚本和 CI 配置确认引用已迁移或有明确保留理由。
- [ ] 3.3 在干净工作树且不初始化 mImageViewer 子模块时运行 `cargo test -p rossi_local_core`、`cargo check -p windcore` 和 FRB/native-assets 目标构建，覆盖 Rossi 声明支持的平台并保存结果。
- [ ] 3.4 通过 Rossi Rust/Flutter 构建门禁后，单独移除 mImageViewer submodule 声明、gitlink 和仅供该依赖使用的同步步骤；验证 `git submodule status`、源码引用扫描及干净检出构建均无残余硬依赖。

## 4. 上游持续同步与归档准备

- [ ] 4.1 提供可重复的上游更新检查流程，输出基准与目标 commit 差异、受影响映射、补丁冲突和测试结果；用两个已知 commit 验证报告可复现。
- [ ] 4.2 更新 Rossi 上游复用审计与构建文档，说明 Wulfperl 边界、锁定 revision、来源追踪、测试入口和回滚步骤；按文档命令完成一次 clean-checkout 演练。
- [ ] 4.3 对照 `rust-core-distribution` 规格执行 OpenSpec 验证，确认 Rossi 端和 Wulfperl 端的规格责任分离，并列出未迁移能力与平台未知项。
