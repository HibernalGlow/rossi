# Design: 阅读器顶栏临时强制超分与就地自动超分快捷面板

## Exact Modification Boundaries (`vendor/rossi`, branch `venire`)

### 1. 会话级临时强制超分与设置变更通知
- **新增** `lib/page/setting/real_sr/service/real_sr_force_upscale.dart`
  - `RealSrForceUpscale.instance`（内存态 `ChangeNotifier`，不写 `SharedPreferences`）：`enabled`、`setEnabled`、`toggle`、`reset`。
- **修改** `lib/page/setting/real_sr/service/real_sr_settings.dart`
  - 新增 `thresholdChanges` 并在 `saveResolutionThreshold` 中通知。
  - 在 `saveScale`、`saveDesktopNcnnMode`、`saveDesktopNcnnNoise`、`saveAndroidNcnnMode`、`saveAndroidNcnnNoise`、`saveTileSize`、`saveNoiseLevel` 保存后调用 `notifyChanges()`，使拓展抽屉内改参实时生效。
- **修改** `lib/page/comic_read/method/local_read_source_adapter.dart`
  - `LocalReadSession.dispose` 中在 `expectedPath` 校验通过后调用 `RealSrForceUpscale.instance.reset()`。
- **修改** `lib/service/reader/reader_session_coordinator.dart`
  - `attachSession` 跨书或来源切换时复位，同一本书重复登记保留状态。
  - `detachSession` 命中当前 `_comicId` 时调用 `RealSrForceUpscale.instance.reset()`。

### 2. 超分调度与门控旁路（本地 GPU + 在线）
- **修改** `lib/reader/super_resolution_gate.dart`
  - `evaluateSuperResolutionUpscaleGate` 新增可选命名参数 `bool force = false`：开启时仍拦截 `<= 0` 非法尺寸或倍率，但跳过 1.1× 显示增益门控与 48 MP 像素上限。
- **修改** `lib/reader/super_resolution_status.dart`
  - `SuperResolutionPageStatus` 与 `resolveSuperResolutionStatus` 增加可选 `skipReason`。
- **修改** `lib/reader/gpu_present_controller.dart`
  - 监听 `RealSrForceUpscale.instance` 与 `RealSrSettings.thresholdChanges`。
  - 新增 `isForceUpscaleEnabled` 与 `isEffectiveUpscaleEnabled`；更新 `_enhancementEnabled`、`setUpscaleEnabled`、`upscaleStatusForPage`、`_logEnhancementBail` 与 `_snapshot`。
  - 增加 `_pageSkipReasons` 映射并保持单文件 `<= 1000` 行。
- **修改** `lib/reader/parts/gpu_present_enhance_part.dart`
  - 新增 `_markSkipped`、`_clearSkippedPagesForReeval`、`_onForceUpscaleChanged`、`_onThresholdChanged`。
  - 若 `_isDenoiseEnabled && !_isUpscaleEnabled`，切换强制超分时调用 `_onModelChanged()` 以避免降噪单段与降噪+超分双段缓存键冲突。
  - `_scheduleEnhancementsSafely` 缓存键使用 `isEffectiveUpscaleEnabled`。
- **修改** `lib/reader/parts/gpu_present_inference_part.dart`
  - 缓存键与 `canUseLocalOnnxDirect` 使用 `isEffectiveUpscaleEnabled`。
  - `forceUpscale == true` 时跳过条件策略与分辨率阈值拦截，并以 `force: true` 调用 `evaluateSuperResolutionUpscaleGate`。
  - 跳过时经 `_markSkipped` 记录具体原因。
- **修改** `lib/reader/parts/gpu_present_translation_part.dart` 的 `_resetEnhancementForTranslation`，译图切换时同步清除旧跳过原因。
- **修改** `lib/reader/translated_page_controller.dart`
  - 译文增强判据改为 `!presenter._c.isEffectiveUpscaleEnabled`。
- **修改** `lib/page/setting/real_sr/service/online_image_processing.dart`
  - `process` 结合调用方传入的 `forceUpscale`（默认关闭） 计算有效超分开关并在强制开启时跳过条件策略与阈值跳过逻辑。
- **修改** `lib/page/comic_read/widgets/image/enhanced_online_page.dart`
  - 订阅 `RealSrSettings.thresholdChanges` 与 `RealSrForceUpscale.instance` 触发 `_reload`。
  - `_process` 显式传入当前会话开关。后台下载及原地转换不读临时状态，避免覆盖其他书的原图。

### 3. 国际化、遥测、顶栏浮层与非模态拓展抽屉
- **修改** `lib/i18n/zh_CN.i18n.json`、`lib/i18n/en_US.i18n.json` 并重新运行 `flutter pub run slang`。
- **修改** `lib/reader/enhancement_telemetry.dart`：新增 `forceUpscale` 字段、`buildTooltip({bool verticalSwipe = false})` 与右键/滑动提示。
- **修改** `lib/page/comic_read/widgets/chrome/top/reader_upscale_status_chip.dart`：将双段 `ConnectedButtonGroup` 融合为单颗 `VenireSwipeToggleCapsule`（移除独立电源键），本地与在线芯片均订阅强制超分与阈值变更，透传实时 `telemetryListenable` / `telemetryBuilder`、`onToggleForceUpscale` 与 `onOpenUpscaleDrawer`；开启强制时显示紧凑「强制」微徽标（底色使用 `onTertiaryContainer` 14% 叠加避免与胶囊填轨融色），右键或滑动关闭时同步重置强制态，宽屏（`>= 520`）横滑、窄屏（`< 520`）竖滑避让外层横滚。
- **修改** `lib/page/comic_read/widgets/chrome/app_bar.dart`：在顶栏 `MouseRegion` 内用 `VenireActionGlowLayer`（`foreground`、`enabled: !eInkInstant && !readSetting.noAnimation`）包裹 `barContent`，承接开关切换光效与点阵波纹。
- **新增** `flutter/packages/venire_design_system/lib/src/ui/venire_swipe_toggle_capsule.dart` 并在 `flutter/packages/venire_design_system/lib/venire_design_system.dart` 导出：跨模块公共 Yoin 改良 Expressive 单胶囊复合开关（临界阻尼零过冲弹簧、打断保速滑动填轨、超椭圆连续圆角形变、桌面瞬时态层、`VenireMotionTier.off` 零挂载、`VenireActionGlowScope` 接线与异步取消回弹保护）。
- **修改** `lib/page/comic_read/widgets/chrome/top/reader_upscale_detail_popover.dart`：改为实时响应的 `StatefulWidget`，增加临时「允许强制超分」卡片与「自动超分设置」快捷卡片（含拓展面板按钮），在顶部状态头卡将 `_StatusPillBadge` 内联于标题行并在右侧增加实时同步的主 `M3ESwitch`（`reader-upscale-popover-master-switch`），保持原有遥测展示文本与底部快捷按钮兼容。
- **修改** `lib/page/comic_read/widgets/chrome/top/reader_translate_detail_popover.dart` 及其分文件 `reader_translate_toolbar_chip.dart`：`ExpressiveTranslateToolbarChip` 由双段 `ConnectedButtonGroup` 切换为复用 `VenireSwipeToggleCapsule`（`reader-translate-status-capsule`，宽屏 `>= 520` 横滑、窄屏 `< 520` 竖滑、右键启停、单击展开、长按触发 `onEditTranslation`）；`ReaderTranslateDetailPopover` 新增可选实时绑定 `stateListenable` / `stateBuilder` / `displayBuilder`、使用 `SingleChildScrollView` 限制最大高度、在顶部状态头卡增加主 `M3ESwitch`（`reader-translate-popover-master-switch`）且底部「译本页/关译文」按钮改为不关闭浮层实时同步。
- **修改** `lib/page/comic_read/widgets/chrome/top/reader_translated_page_chip.dart`、`lib/page/comic_read/widgets/chrome/top/reader_online_translated_page_chip.dart`：向 `ExpressiveTranslateToolbarChip` 透传实时 `stateListenable` / `stateBuilder` / `displayBuilder`。
- **新增** `lib/page/comic_read/widgets/settings/rossi_reader_super_resolution_drawer.dart`：复用 `SuperResolutionSection(showTitle: false)`（及非多引擎平台的 `RealSrModelManagementSection(grouped: true)`）与顶部临时强制超分卡片。
- **修改** `lib/page/comic_read/view/comic_read.dart`、`lib/page/comic_read/view/parts/comic_read_view_part.dart`、`lib/page/comic_read/widgets/chrome/reader_toolbar_rows_part.dart`、`lib/page/comic_read/widgets/settings/sections/super_resolution_section.dart`、`lib/page/setting/real_sr/widgets/upscale_conditions_card.dart`：接入统一 `_ReaderSideDrawerKind` 状态（`>= 600dp` 走 `VenireNonModalSideDrawer`，`< 600dp` 走 `VenireAdaptiveSheet`）、顶栏溢出菜单入口及跨组件监听同步。


### 4. 扩展与回归范围
内存状态与抽屉为独立组件，单胶囊复合开关抽象在 `venire_design_system` 中。Rossi 现有私有调度队列、顶栏构建和会话释放没有外部拦截接口，以上清单列出直接接入位置，顶栏补丁见第 5 节。未修改 Rust 引擎、译图合成安全限制或后台下载策略。

- `flutter/packages/venire_design_system/test/venire_swipe_toggle_capsule_test.dart` 覆盖单击、右键、横/竖滑、RTL、长按、异步回弹、`VenireMotionTier.off` 零挂载及响应光效。
- `test/real_sr/real_sr_force_upscale_test.dart` 覆盖通知、会话切换和在线处理隔离。
- `test/reader/super_resolution_gate_test.dart` 与 `test/reader/gpu_present_controller_test.dart` 覆盖门控、阈值重评和跨页呈现。
- `test/comic_read/reader_upscale_status_chip_test.dart` 覆盖单胶囊融合、右键复位强制态、顶栏浮层顶部主开关与抽屉。
- `test/comic_read/reader_translate_status_chip_test.dart` 覆盖翻译单胶囊融合（宽/窄屏滑动、右键、长按编辑）、展开浮层顶部主开关与底部切换实时不关闭、`VenireMotionTier.off` 零挂载及响应光效。
- `test/reader/gpu_present_translated_sr_cases.dart` 用模拟推理桥检查已跳过译图的强制重试。压缩译图阈值测试使用满足显示增益的视口。

### 5. 顶栏增量补丁与验证边界

专属 Rossi 仓库的 `openspec/changes/add-reader-force-upscale-and-quick-settings/reader-capsules.patch` 仅封装以下 18 个顶栏、文案和测试文件。以 Rossi `venire` 的 `31cf22f0d2c1f74129f6a1386a477d57b0555abb` 为基线，先应用 `fix-reader-mlkit-overlay/reader-overlay.patch`。运行时还需第 1、2 节的强制超分逻辑、第 3 节的抽屉与顶栏宿主接线及 Venire 共享设计系统。它们由各自工作树提供，不打包并行修改。当前子模块已含实现，无需再应用。专属仓库 main 只同步工件。

- `lib/page/comic_read/widgets/chrome/top/` 下，`reader_translate_detail_popover.dart` 的 `_ReaderTranslateDetailPopoverState.build` 监听当前页、权重下载、整章队列和来源。当前页正在生成或下载权重时禁用两个切换入口。完成后直接切换且保留浮层。两个 part 分别为 `reader_translate_toolbar_chip.dart` 的 `ExpressiveTranslateToolbarChip.build` 和 `_buildCompactBadge`，以及 `reader_translate_detail_cards.dart` 的 `_TranslateBentoCard`、`_StageStatusPill`、`_TranslatePillBadge` 和 `_ChapterPageStatusStrip`。
- 同目录 `reader_translated_page_chip.dart` 和 `reader_online_translated_page_chip.dart` 的 `_build` 在点击时重新调用 `readState`，在线入口同时检查 `inputReady()`。长按编辑沿用本地可编辑页的回调。
- 同目录 `reader_upscale_status_chip.dart` 的本地、在线状态和 `_ExpressiveUpscaleToolbarChip.build`，以及 `reader_upscale_detail_popover.dart` 的 `_ReaderUpscaleDetailPopoverState.build`、快捷卡和状态徽标。两个浮层主开关用 `M3ESwitch.semanticLabel` 表示下一步操作。卡片和徽标复用 `AppShape` 的超椭圆形状。两种胶囊及浮层忙碌指示器最小为 24 dp。胶囊在关闭动效时使用静态图标，标准档使用光晕，丰富档才增加粒子。
- `lib/reader/enhancement_telemetry.dart` 的 `ReaderEnhancementTelemetry.buildTooltip` 与第 3 节所列两份词表及 `lib/i18n/strings.g.dart`、`strings_zh_CN.g.dart`、`strings_en_US.g.dart`。手势、开关、进度提示和 `ocr.readerHint` 同步中英文。
- `test/comic_read/` 下 `reader_translate_status_chip_test.dart`、`reader_upscale_status_chip_test.dart` 的 `main` 验证开关语义、状态变化和交互。`reader_top_bar_layout_test.dart` 的 `main`、`_segments` 及 `reader_top_bar_capsule_cases.dart` 的 `_registerCapsuleLayoutCases` 检查 11 种宽度和两档字号。`reader_top_bar_icon_gap_test.dart` 的 `_runRects` 和 `main` 测量连接段、控件和组的间距，分别为 2、4 和 12 dp。保留隐藏槽归零与窄屏菜单检查。
