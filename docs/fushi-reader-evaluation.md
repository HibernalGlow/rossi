# Fushi 漫画阅读器深度评估与 Rossi 移植优化路线

> 调研日期：2026-12-17  
> 调研对象：`/Users/glow/Base/Code/Freya/fushi-wt/venire-player-interactions`（Fushi Flutter 主应用，`fushi/lib/src/media/manga/`、`fushi/lib/src/reader/`、`docs/specs/`）  
> 目标落点：Rossi 漫画阅读器（`vendor/rossi/lib/page/comic_read/`、`vendor/rossi/rust/gpu_present/`）  
> 范围说明：排除 OCR 识别与语言学习/Anki/SRS 链路，聚焦漫画阅读器本体、画质呈现管线与高频交互状态机。

---

## 1. 背景与核心结论

Fushi 的漫画阅读器基于 **WebView + 注入 JS 手势机 + Rust CPU 重采样/JPEG 编解码** 构建；Rossi 则是 **Flutter 原生控件 + `ReaderSeamlessCubit` 半无缝槽位 + Metal / DXGI / wgpu 零拷贝 GPU 渲染**。

对比双方源码后，结论很明确：

1. **Rossi 在底层渲染与部分交互上已经领先**：例如 Metal/wgpu 2-Pass Lanczos3 零拷贝呈现、`R8Unorm` 灰度通路、半无缝章节拼接（`ReaderSeamlessCubit`）、页面排序四档与手动重排、放大镜（loupe）、以及带首拍帧循环确认防卡顿误连翻的键盘长按控制器（`ReaderKeyboardController` + `ReaderKeyboardRepeatTiming`）。
2. **Fushi 仍有三类高价值资产值得吸收**：
   - **纯函数排版与高频交互状态机**：按独占宽页分段配对 + 锚点段偏移、会话级非连续跳转历史栈（含滑块同话落点刻度）、导航同错去重守卫、稀疏 JSON 每书覆写、连续模式切章阻力三档、在线缩略图可见优先预取。
   - **画质与超分实测结论**：缩小显示时的面积平均 vs Lanczos3、文字感知 Gamma 校正（框内 sRGB 保笔画、框外线性光保网点明度）、灰度图 ICC Profile 保留（防暗部发灰）、以及超分模型选型（ArtCNN C4F32 / waifu2x `swin_unet`）、跳算门控（`displayWidth >= sourceWidth * 1.1`）与 `swin_unet` 分块接缝参数（384 块 + 64 上下文）。
   - **在 Rossi GPU 架构下可降维重写的视觉特性**：Fragment Shader 仿真卷页（Rossi 直接用现有 GPU 纹理，省掉 Fushi WebView 的截图与 JPEG 编解码）和 AI 分镜检测 + GPU 弹簧镜头导航。

---

## 2. 逐项对比与取舍矩阵

| 模块 / 能力 | Fushi 实现位置 | Rossi 现状核实 | 处置结论 |
| :--- | :--- | :--- | :--- |
| 双页宽页独占 + 分段锚点偏移 | `manga_spread_model.dart` | `read_mode_utils.dart` 无宽页独占、无锚点段偏移，卷中出现宽页后「首页留白」对后续段失效 | **P0 移植** |
| 会话级非连续跳转历史栈 + 滑块刻度 | `manga_jump_history.part.dart` | `comic_read` 中无对应实现 | **P0 移植** |
| 导航统一错误边界与同错去重 | `manga_chapter_navigation_guard.dart` | 各导航入口分散处理错误 | **P0 移植** |
| 长按方向键连发防风暴 | `manga_held_turn_gate.dart` | `reader_keyboard_controller.dart` 已有更精细的单次计时器 + 首拍帧循环确认 | **跳过（Rossi 已更优）** |
| 工具栏自定义布局 | `manga_control_layout.dart` | `model/reader_toolbar_customization.dart` 已存在 | **参考其 `foldPriority` 降级思路，不重复建模型** |
| 缩小防摩尔纹 + 文字感知 Gamma + ICC | `2026-11-20-manga-upscale-design.md` | `gpu_present` 当前仅 Lanczos3，未对灰度 ICC TRC 与文字感知 Gamma 做区分 | **P1 GPU Shader 融合** |
| 超分模型选型、跳算门控与分块接缝 | `2026-11-20-manga-upscale-design.md` | `enhance.rs` 已有选轨与 `Bypass`，缺少跳算门控与 `swin` 384/64 分块约束 | **P1 调度与参数优化** |
| 仿真卷页（Fragment Shader） | `reader/page_curl/page_curl.dart` | 无仿真卷页 | **P1 GPU 零截图实现** |
| 稀疏 JSON 每书覆写 | `manga_reader_preferences.dart` | 阅读偏好偏全局/整对象覆写 | **P1 偏好架构升级** |
| 连续模式切章阻力三档 | `continuous_chapter_turn_resistance.dart` | 半无缝过渡卡片固定边界行为 | **P2 体验增强** |
| 在线缩略图可见优先预取 | `manga_page_thumbnail_prefetcher.dart` | 需结合现有 `ReaderImagePrefetchController` | **P2 体验增强** |
| AI 分镜检测 + 弹簧镜头导航 | `manga_panel_navigation.dart`、`manga_panel_prewarm.dart` | 无分镜逐格导航 | **P2 ONNX + GPU 相机实现** |
| 墨水屏每 N 页全刷 | `eink_full_refresh.dart` | 无 EPD 全刷机制 | **P2 Android 可选增强** |
| Shadow DOM 连续无缝章节 | `2026-11-07-continuous-seamless-chapters-design.md` | 已有原生 `ReaderSeamlessCubit` | **跳过（WebView 专属）** |
| Anki / SRS / 词典 / 朗读 / `fushi_sched` | `srs/`、`dictionary/`、`tool/sched/` | 非 Rossi 目标域 | **跳过** |

---

## 3. 结合 Rossi GPU 渲染管线的三项核心降维优化

1. **文字感知 Gamma 缩放直接进 GPU Pass**：Fushi 受限于 WebView 只能在 CPU Rust 中做双路径重采样并重新编码 JPEG；Rossi 可在 `wgpu_resampler` / `MetalZeroCopyResampler` 中新增面积平均内核与可选文字框羽化遮罩输入，在单次 GPU Pass 中完成框内 sRGB + 框外线性光混合，零 JPEG 重编码、亚毫秒级。
2. **零截图 GPU 仿真卷页**：Fushi 为绕开 WebView 限制，每次卷页必须执行 `takeScreenshot()` → JPEG 编码 → `instantiateImageCodec` → 双 rAF 等待；Rossi 已持有当前页与邻页的 `MTLTexture` / `CVPixelBuffer` / `wgpu::Texture`，直接将两张纹理绑定到圆柱卷曲 Fragment Shader，即可实现 0 延迟、120fps 跟手卷页，并完整复用书脊约束投影算法。
3. **AI 分镜检测 + GPU 视口相机**：借助 `MangaPanelPrewarmer` 的单飞追新预热（翻页不堆积陈旧推理），将归一化 `PanelRect` 直接映射为 GPU 呈现器的目标视口矩阵，配合 `VenireMotion` 临界阻尼弹簧做推拉镜头，缩放时由 GPU 按实时倍率重采样，彻底规避 WebView CSS `transform` 模糊与掉帧。

---

## 4. 分阶段移植路线

- **Phase 0（P0，本轮优先落地）**：
  - 双页宽页独占分段配对 + 锚点段偏移（`read_mode_utils.dart` + 全量单测）。
  - 会话级非连续跳转历史栈与同话滑块落点刻度模型（`model/reader_jump_history.dart` + 单测）。
  - 导航同错去重守卫（`controller/reader_navigation_notice_guard.dart` + 单测）。
- **Phase 1（P1，GPU 画质与核心体验）**：
  - `gpu_present` 核查灰度 ICC TRC 保留、补充面积平均/文字感知 Gamma 采样选项、在超分调度接入跳算门控与 `swin` 384/64 分块约束。
  - 将 `ReaderJumpHistory` 接入 `comic_read` 顶栏/底栏滑块与跳转入口，以及将宽页独占与锚点偏移接入 `ReaderSeamlessCubit`。
  - 零截图 GPU 仿真卷页原型与稀疏 JSON 每书覆写。
- **Phase 2（P2，进阶能力）**：
  - AI 分镜检测 + 单飞预热 + GPU 弹簧镜头导航。
  - 连续模式切章阻力三档、在线缩略图可见优先预取与 Android 墨水屏全刷。

## 5. 5.2 GPU 管线源码核查结果（2026-12-17）

- **灰度 ICC / `R8Unorm` 路径**：`vendor/rossi/rust/gpu_present/src` 中检索 `icc` 命中 **0 处**；`wulfperl/src/exif_orientation.rs:2` 明确注明「字节入口不依赖 WIC，不覆盖 ICC/颜色管理」。`wgpu_resampler/source.rs` 对 `is_luma8()` 源创建 `wgpu::TextureFormat::R8Unorm` 并直接上传原始 `u8` 字节。
- **采样着色器 (`shaders/gpu_lanczos.wgsl`)**：
  - `expand_source()` 将 `R8Unorm` 直接映射为 `vec4<f32>(c.r, c.r, c.r, 1.0)`，未做 ICC TRC / Gamma 解码。
  - `fs_mip` 直接在编码像素空间做 2×2 平均 `(a + b + c + d) * 0.25`，而非线性光空间；参考 Fushi 实测，剥离灰度 ICC 会令暗部漂移（12→20），线性光降采样可降低约 30% 网点明度误差（12.8→9.1）。
  - 已具备 **2-Pass 可分离可变宽 Lanczos3**（`fs_lanczos_h` + `fs_lanczos_v`，`Rgba16Float` 中间缓冲保留负瓣，13+13 = 26 taps vs 13×13 = 169 taps）、mipmap 预滤（将 `residual_scale` 钉在 `[0.5, 1)`，`MAX_LANCZOS_RADIUS = 8`）以及 `filter_mode == 2u` 轻量 4 邻域 Laplacian 锐化。
  - **缺口**：尚无无负瓣的纯 **box / 面积平均** 缩小档（用于小字/注音防振铃），也未支持线性光 mip 或文字感知 Gamma 混合。
- **超分缓存与门控 (`src/enhance.rs`)**：
  - 已具备 `EnhancedStore`（`MAX_PAGES = 6`，`MAX_BYTES = 256 * 1024 * 1024`，按 `(index, epoch)` 键管理并支持 `retain_epoch`）、`prefers_enhanced(enhanced_present, bypass)`、`Bypass(AtomicBool)` 原图对比（不删超分像素）以及 `STATS_CURRENT_INDEX` / `STATS_USED_ENHANCED` 统计常量。
  - **缺口**：尚无 `displayWidth < sourceWidth * 1.1` 跳算门控、无 `48 MP` 输出像素上限，且 `enhance.rs` 中未见 `swin_unet` `tile=384 / context=64` 分块约束。
