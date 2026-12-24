# Design

## Context

参见 `proposal.md` 的 Why。当前同级 `/Users/glow/Base/Code/Freya/rossi` 是 Rossi 的独立主仓，`Venire/vendor/rossi` 是同一上游仓库的 `venire` 工作分支检出，存在独立未提交 Flutter 改动。Rossi Rust 的 `local_core` 依赖 mImageViewer 的两个 crate，并通过 `upstream_sources.json`、`#[path]`、构建脚本、测试夹具和模型 URL 使用更多上游内容。mImageViewer 仓库当前可见 checkout 在 `venire` 分支，HEAD 为 `b3c94aaa5bc6acd62129323206cbde01d631af33`，其 remote 指向 `HibernalGlow/neoxide`，不是原始上游 remote。模型文件在该检出中是 Git LFS 指针。

## Goals / Non-Goals

**Goals:**
- 让 Rossi Rust workspace 在不检出 mImageViewer 完整 Git 仓库时可构建、测试。
- 保留 Wulfperl 的独立历史、可固定消费版本和可审计的上游来源。
- Rossi 消费端通过固定的 Wulfperl revision 接入，开发者可在同级工作区本地联调，但提交配置不包含绝对路径。
- 将 Wulfperl 的产品/核心规格放在 Wulfperl 项目，Rossi OpenSpec 只定义消费端契约。

**Non-Goals:**
- 不把 Wulfperl Git 仓库嵌套在 Rossi 工作树内，也不把它作为 Rossi 的本地 `path` 依赖发布。
- 不将完整 mImageViewer 历史导入新仓库，不声称 `git subtree split` 能自动识别已重排的源码。
- 不迁移 mImageViewer UI、应用壳、完整插件宿主或无 Rossi 消费者的 crate。
- 不改写 Rossi 的 FRB API 根目录、Flutter UI 或产品行为。

## Decisions

1. **Wulfperl 仓库与 Rossi 并列，OpenSpec 消费契约留在 Rossi。** Wulfperl 是独立 Cargo 源仓库，应与 Rossi 同级，例如 `/Users/glow/Base/Code/Freya/Wulfperl`。将其放进 Rossi 工作树会造成嵌套 Git 仓库和发布/CI 易混淆。当前变更的验收主体是 Rossi 如何锁定、构建和审计 Wulfperl，因此 OpenSpec 放在 Rossi；Wulfperl 建成后，其自身 Rust crate 规格应迁入 Wulfperl 的 OpenSpec，Rossi 不复制核心内部规范。

2. **以精选快照加来源映射同步，不合并完整无关历史。** 初始 Wulfperl 提交记录 mImageViewer 上游 URL、明确的原始上游 commit、选择路径和改造清单。当前 checkout 的 remote/HEAD 不能单独证明目标“上游最新”，实施时须再读取子模块 gitlink、Rossi 同步记录及原始上游 remote refs，确定真实基准。之后按路径和映射生成候选变更，再由维护者审查合入；不用 `--allow-unrelated-histories` 作为文件映射机制。

3. **保留 Cargo git revision 锁定，支持无绝对路径联调。** Rossi 发布/CI 依赖通过 `git` + `rev` 固定 Wulfperl。需要本地联调时用 Cargo `[patch]` 或工作区覆盖机制临时指向同级目录，不能把本机路径提交进清单或锁文件。

4. **先迁移所有构建依赖，再移除 mImageViewer gitlink。** 迁移范围以真实引用清单为准，至少包含 `local-adjust-core`、`unrar-patched`、`upstream_sources.json` 选择的源文件、`#[path]` 直接包含的模块、构建检查读取的文件和测试夹具。模型大文件使用固定下载地址与 SHA-256，Wulfperl 不承载 LFS 指针伪装成模型内容。只有全仓引用检查及离线/干净检出构建验证证明无剩余强依赖后，才删除 Rossi 的 mImageViewer gitlink 与同步脚本依赖。

5. **保持 `windcore` 作为 Rossi 的 FRB facade。** Wulfperl 不依赖 Flutter/JVM，不包含 Rossi 的 FRB 生成桥接；Rossi 继续控制 `rust/Cargo.toml`、FRB 配置和平台宿主，降低一次性切换的构建风险。

## Risks / Trade-offs

- [选择范围遗漏隐式构建输入] → 从 Cargo manifests、构建脚本、JSON 源码映射、`#[path]`、模型路径和测试夹具反向枚举，并设置扫描门禁。
- [初始代码提取后难以同步上游] → 每个文件保留 SPDX/来源注释，维护逐文件映射和上游基准 commit，更新以审查后的 patch/同步脚本进行。
- [Cargo Git 依赖增加首次 CI 网络获取量] → Wulfperl 限制为必要源码及轻量 crate，利用 Cargo 缓存；保持 revision 固定。
- [原始 mImageViewer remote 状态不明] → 实施前从原始上游仓库确认目标 commit，并对照 Rossi 实际 gitlink 与同步清单，不能把当前 `neoxide` remote HEAD 称作最新上游。
- [模型 LFS 指针被误迁移] → Wulfperl 保存模型标识、来源 revision、下载策略和校验摘要，不把 133 字节指针当有效模型。

## Migration Plan

1. 在同级创建 Wulfperl 独立 Git 仓库并初始化其 OpenSpec，固定实际确认的 mImageViewer 来源基准。
2. 先抽取可独立构建的 crate 与源码映射输入，补齐 Wulfperl 的测试、许可证和同步清单。
3. Rossi 逐组切换为 Wulfperl 固定 revision，运行各 crate 测试、workspace 检查、FRB 构建与 Flutter native-assets 验证。
4. 在干净检出且无 mImageViewer 子模块的临时工作树验证完整支持目标；确认无残余路径引用后，单独提交删除 gitlink 与旧同步机制。
5. 若任一平台验证失败，恢复 Rossi 对上一个固定版本/子模块基线的依赖；Wulfperl 仓库保留，不强行删除上游兼容路径。

## Open Questions

无。Wulfperl 远端仓库的 GitHub 地址在创建远端前由项目所有者确定，初始联调可使用本地同级仓库和固定本地 commit。
