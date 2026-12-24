# Spec Delta

## Purpose

定义 Rossi 如何使用独立维护的 Wulfperl Rust 核心，并确保依赖可复现、核心可脱离上游完整仓库构建、上游来源可审计。

## ADDED Requirements

### Requirement: Rossi SHALL consume a pinned Wulfperl revision

Rossi 的 Rust 构建 MUST 使用明确固定的 Wulfperl revision，使相同 Rossi 源码在不同构建环境解析到相同核心源码。

#### Scenario: Clean checkout resolves the declared core
- **WHEN** 构建者在干净检出中初始化 Rossi 的 Rust 依赖
- **THEN** Cargo 获取声明的 Wulfperl revision 并完成依赖解析

#### Scenario: Core revision changes
- **WHEN** Rossi 更新 Wulfperl revision
- **THEN** 变更记录 MUST 标明旧 revision、新 revision 和对应验证结果

### Requirement: Rossi Rust build SHALL NOT require the full mImageViewer checkout

Rossi 的 Rust workspace MUST 能在没有 mImageViewer 完整检出目录的环境中解析、测试和构建。

#### Scenario: Build without upstream checkout
- **WHEN** 构建环境只检出 Rossi 与其声明的 Cargo 依赖
- **THEN** Rossi Rust workspace 的依赖解析、测试和目标构建均不访问 mImageViewer 完整仓库路径

### Requirement: Wulfperl upstream provenance SHALL remain auditable

Wulfperl 中源自 mImageViewer 的代码 MUST 记录上游仓库、基准 commit、提取路径、许可证以及 Rossi 本地补丁，使后续同步可以区分上游变化与 Rossi 改动。

#### Scenario: Review an upstream update
- **WHEN** 维护者准备同步新的 mImageViewer commit
- **THEN** 提取清单能指出受影响的上游路径、本地路径、补丁状态和需运行的验证

#### Scenario: Audit a redistributed crate
- **WHEN** 用户或维护者审查 Wulfperl 中的上游代码
- **THEN** 对应许可证和来源声明可在仓库中找到，且与实际提取内容相符
