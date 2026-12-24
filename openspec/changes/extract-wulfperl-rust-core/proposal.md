# Proposal

## Why

Rossi 当前通过 `vendor/mimageviewer` 嵌套仓库获取本地阅读核心所需的 Rust 代码。这个嵌套仓库体量大、历史噪声多，导致 Rossi 的构建、分发和上游同步都依赖一棵不属于 Rossi 的完整源码树。现在将 Rossi 实际使用的框架无关 Rust 能力收敛到专属项目 **Wulfperl**，可以缩小依赖边界，同时保留 mImageViewer 来源与后续同步基准。

## What Changes

- 在 `/Users/glow/Base/Code/Freya/` 下建立与 `rossi` 并列的 Wulfperl 独立 Rust 仓库，承载 Rossi 使用的 mImageViewer 精选核心与 Rossi 适配后的框架无关 crate。
- 第一阶段迁移 `local-adjust-core`、`unrar-patched`，并登记当前上游 commit、提取路径、许可证和本地补丁。
- 将 Rossi `local_core` 从 `vendor/mimageviewer` 相对路径依赖改为固定 Wulfperl revision 依赖。
- 为 Wulfperl 建立上游同步清单和可重复执行的同步检查，覆盖 Rossi Rust 当前全部上游源码选择、直接源码引用、编译检查、测试夹具与资源定位，区分直接移植、类型剥离和 Rossi 兼容改写。
- 保留 Rossi 的 `windcore` 与 Flutter Rust Bridge 入口作为适配层，避免第一阶段改变 FRB 生成根目录。
- **BREAKING**：Rossi 的构建环境不再要求检出 `vendor/mimageviewer` 才能编译迁移后的本地核心。
- 本变更不迁移 mImageViewer 的完整桌面 UI、QuickJS 应用层或未被 Rossi Rust 核心实际使用的 crate。大体积模型继续按固定 revision 与摘要获取，不作为 Git 普通文件复制进 Wulfperl。

## Capabilities

### New Capabilities

- `rust-core-distribution`: Wulfperl 为 Rossi 提供可锁定版本、可独立测试、带来源追踪的 Rust 核心分发能力。

### Modified Capabilities

- 无。

## Impact

- 影响 `rust/Cargo.toml`、`rust/local_core/Cargo.toml`、本地核心构建脚本、上游复用清单和 Rust 测试。
- 新增 Wulfperl 仓库及其 OpenSpec 规格，Rossi 仅维护消费端接线与兼容适配。
- Venire 后续只需更新 Rossi 子模块 gitlink 和 Wulfperl revision，不再携带 mImageViewer 嵌套子仓库作为 Rossi 构建前置条件。
