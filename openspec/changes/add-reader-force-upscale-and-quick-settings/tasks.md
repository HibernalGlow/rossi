# Tasks

- [x] 1. 创建 OpenSpec 变更工件与 `rossi-reader-enhancements` spec delta
- [x] 2. 新增 `RealSrForceUpscale` 内存态服务、补齐 `RealSrSettings` 变更通知并在会话退出时自动重置
- [x] 3. 接通 `super_resolution_gate`、`GpuPresentController`、`OnlineImageProcessing`、`EnhancedOnlinePage` 与 `TranslatedPageController` 的强制超分旁路与跳过重算逻辑
- [x] 4. 补齐中英 slang 文案并重新生成 `strings*.g.dart`
- [x] 5. 升级 `ReaderEnhancementTelemetry`、`ReaderUpscaleStatusChip`、`ReaderUpscaleDetailPopover` 并新增 `RossiReaderSuperResolutionDrawer` 接入阅读器顶栏与自适应抽屉/弹层
- [x] 6. 补充/扩展单元与组件测试并全部通过
- [x] 7. 运行相对导入检查、`dart analyze`、行数核查与 OpenSpec 严格校验
- [x] 8. 在 `venire_design_system` 新增 `VenireSwipeToggleCapsule` 并在 Rossi 顶栏超分入口融合为单胶囊复合开关（方案 A + Yoin 改良 Expressive + `VenireActionGlowLayer`）
- [x] 9. 补充单胶囊组件与顶栏集成测试并通过分析、测试与 OpenSpec 严格校验
- [x] 10. 验证翻译胶囊、两个浮层顶部主开关及翻译完成后就地关闭。

## 验证记录
### 顶栏翻译和超分浮层联动
- Rossi 定向 Flutter 回归共 11 个文件，171/171 通过。其中顶栏布局与间距 88/88 通过，覆盖宽窄屏、字号、浮层和隐藏槽。本轮已修复历史记录里的 32 项旧断言。
- 在线入口使用模拟翻译控制器验证在 360 × 640 视口生成期间打开面板，完成后就地关闭译文。设计系统 `venire_swipe_toggle_capsule_test.dart` 8/8 通过。
- 13 个手写文件定向 `dart analyze` 无问题，格式检查通过，最长 967 行，无新增相对导入。专属仓库增量补丁用临时索引在前置补丁上执行 `git apply --cached --check`，实际应用后的树与预期一致。
- 本变更在 Venire、Rossi 子模块和专属仓库均通过严格校验。Venire 全仓规格 12/13 通过，已有 `ptilo-reader-auto-save` 的 Purpose 长度警告仍在。
- Needs Verification — ADB 记录确认 Ptilo 第 1 页读取了 ML Kit 轻量缓存并加载了译文层，详见 `fix-reader-mlkit-overlay` 任务 1.3。尚缺首次推理、本次顶栏版本的桌面和移动端截图验收，暂不归档。

### 历史记录（单胶囊复合开关 + Yoin 改良 Expressive）
- `venire_design_system`：`dart analyze` 无 error/warning（仅 2 条 Flutter v3.47 `flutter/material.dart` 弃用 info）；`test/venire_swipe_toggle_capsule_test.dart` **8/8 通过**。
- `vendor/rossi`：`dart analyze` 定向 4 个修改/新增文件 **No issues found**；新增修改未引入相对导入。
- `vendor/rossi` Flutter 测试：`test/comic_read/reader_upscale_status_chip_test.dart` **8/8 通过**、`test/real_sr/real_sr_force_upscale_test.dart` **5/5 通过**；`test/comic_read/reader_top_bar_icon_gap_test.dart` 存在 5 项存量失败（旧断言仍查 `ReaderToolbarIconButton`/`ReaderToolbarGroup`，现为 `ConnectedButtonGroup`）；`test/comic_read/reader_top_bar_layout_test.dart` 56/83 通过、27 项存量失败（旧断言查 `ReaderToolbarIconButton` 及旧文案 `"超分"`/`"翻译"`），全部宽窄屏零溢出、外部源响应式排布及窗口跨档拖拽测试均通过。
- 行数核查：`venire_swipe_toggle_capsule.dart` 914 行、`reader_upscale_status_chip.dart` 713 行、`app_bar.dart` 740 行（均 `<= 1000` 行）。
- OpenSpec 严格校验：`openspec validate add-reader-force-upscale-and-quick-settings --strict` 在根仓与 `vendor/rossi` 均通过。
- 尚未进行真机/桌面实际视觉截图与真实模型推理验收，暂未归档或提交。

### 上轮（临时强制超分与就地快捷面板）
- macOS 下 6 个 Flutter 测试文件共 77 项通过，含模拟 GPU 呈现与模拟推理桥。未做真机模型和宽窄屏截图验收。
- 本变更严格校验通过。Venire 全仓严格校验 12/13，另有 ptilo-reader-auto-save 的 Purpose 长度警告。
- 定向分析无错误。comic_read.dart 保留 3 条已有警告，涉及未使用导入、字段和方法。相对导入脚本报告仓内 63 处存量引用，本次未新增。手写改动文件均不超过 1000 行。
