# Proposal: 阅读器顶栏临时强制超分与就地自动超分快捷面板

## Why
- 用户在阅读过程中遇到被自动超分策略（分辨率阈值、条件超分跳过、1.1× 显示增益门控、48 MP 输出上限或全局/书级关闭）跳过的页面时，只能逐项修改持久化设置，无法在当前阅读会话内用一个临时开关直接强制超分。
- 调整自动超分设置（全局自动超分开关、分辨率阈值、条件超分开关、引擎/模型/预超分/条件规则）目前必须退出顶栏进入阅读设置页，打断连续阅读。

## What Changes
- **会话级临时「允许强制超分」开关**：仅存内存、不写持久化存储，在当前阅读会话翻页间保持生效，退出阅读会话时自动归零。开启后无视分辨率阈值、条件跳过规则、1.1× 显示增益门控与 48 MP 像素上限（仅保留非法尺寸保护），同时覆盖本地 GPU 与在线图像管线。
- **顶栏超分浮层实时调节与拓展面板**：升级顶栏超分状态详情浮层（`ReaderUpscaleDetailPopover`）为实时响应浮层，内置临时强制超分开关与常用自动超分快捷控件（全局自动超分、分辨率阈值、条件超分），并提供「拓展面板」入口在 `>= 600dp` 视口打开非模态右侧抽屉（`VenireNonModalSideDrawer`）、在 `< 600dp` 视口打开自适应弹层（`VenireAdaptiveSheet`），原地复用 `SuperResolutionSection` 调整完整超分配置。
- **翻译入口复用单胶囊复合开关与浮层顶部即时主开关**：将顶栏翻译入口（`ExpressiveTranslateToolbarChip`，本地与在线共用）统一接入 `VenireSwipeToggleCapsule` 并移除独立电源段按钮；同时在超分详情浮层（`ReaderUpscaleDetailPopover`）与翻译详情浮层（`ReaderTranslateDetailPopover`）顶部状态头卡均增加实时同步的 `M3ESwitch` 主开关，翻译浮层底部切换按钮亦不再强行关闭浮层。

## Impact
- Capability：`rossi-reader-enhancements`
- 目标子模块：`vendor/rossi`（`venire` 分支），不修改上游其他子模块。
- 视觉契约：遵循根 `venire.DESIGN`（`M3ESwitch`、`ConnectedButtonGroup`、`CommonPopupSurface`、`VenireNonModalSideDrawer`、`VenireAdaptiveSheet`、语义 `ColorScheme` 与等宽数字），不修改 `venire.DESIGN` 或任何 `locked` 路径。
