# ADR-0025：借鉴 Fushi 能力的 Rossi OCR 与阅读器增强方案

- **状态**：实施中（Phase 1 & Phase 2 已落地，待真机/端到端回归与 Phase 3）
- **日期**：2026-12-05
- **适用范围**：`vendor/rossi`（`venire` 分支，后续可干净 `merge` / `cherry-pick` 反补 `HibernalGlow/rossi` 主仓）
- **关联文档**：[ADR-0018（OCR 翻译成品页）](0018-ocr-translation-completed-page.md)、[ADR-0024（无损显示图像处理）](0024-non-destructive-display-image-processing-tier.md)

## 1. 调研结论与定位差异

通过对 `Fushi`（`hajisensai/Fushi`，`develop` 分支）漫画 OCR 与阅读器子系统的源码级调研，核心结论如下：

1. **翻译方向互补，Rossi 已在翻译与成品页链路上领先**：
   - Fushi 定位为沉浸式语言学习工具（点词查词 + Anki/FSRS 制卡），其 `feature-blacklist.md` 明确**永久禁止**阅读器接入机器翻译/AI 翻译与 AI 字幕翻译。
   - Rossi 已具备完整的成品页流水线（检测 → 识别 → Apple 系统端侧翻译/OpenAI 批量/Hy-MT2/Index-Translate + 术语表 → LaMa 擦字 → Flutter CJK 译文回填），在「直接看中文译文」场景下领先于 Fushi。
2. **Fushi 在轻量 OCR、像素级后处理、画质保护与阅读交互上优势显著**：
   - **轻量多模型 OCR**：Fushi 已移除 441 MB 的 `kha-white/manga-ocr`，默认采用 ~42 MB 的逐列 CTC 管线（`ogkalu/comic-text-and-bubble-detector` int8 11 MB + `PP-OCRv6_small_det` 9.8 MB + `Kellenok/PP-OCRv6_manga` v0.3 21 MB），并提供 `charspot-small`（44 MB，JMangaBench CER 1.14% / 整块全对 93.6%）、`PP-OCRv6_medium`（中文）、`PP-OCRv5_korean`（韩漫）等可选档。
   - **像素级去振假名与叠框净化**：在逐列识别前通过跨轴墨迹投影剥离贴边振假名带、按墨迹厚度复核注音列，并在整页收尾剔除包含多个叶子块的容器大框与横排包含重复框。
   - **置信度驱动的 VLM 视觉精修**：仅将低置信度或可疑乱码块裁图送用户自配 VLM 重读，带几何容量防幻觉校验、字符 Dice 防串号校验与裁图 SHA-1 缓存。
   - **文字感知画质增强**：利用 OCR 文字块遮罩（外扩 2 px + $\sigma=1.5$ 羽化），在缩放时让框内走 sRGB、框外走线性光 Gamma 校正；在 AI 超分时框外走 `ArtCNN` / `waifu2x noise1`、框内走 `Catmull-Rom` / `scale2x`，兼顾网点观感与小字/假名锐利度。
   - **高频阅读交互**：气泡原位放大（Bubble Zoom）、分格检测与逐格聚焦（Panel Focus）、底部/侧边台词栏（Rossi 可升级为原文/译文双语台词栏）、书级稀疏覆盖偏好、放大态边缘防误翻页、多预设点击热区与跳转历史栈。

## 2. 许可与反补边界

- **严禁拷贝 Fushi 源码**：Fushi 采用 **GPL-3.0 + Section 7 附加条款**，所有增强均在 `vendor/rossi` 中基于架构与算法思路**独立洁净室重写**。
- **模型许可约束**：
  - 允许默认引导下载（Apache-2.0 / MIT）：`ogkalu/comic-text-and-bubble-detector`、`PP-OCRv6_small_det`、`Kellenok/PP-OCRv6_manga`、`PP-OCRv6_medium_rec`、`PP-OCRv5_korean_rec`、`ArtCNN_C4F32`、`waifu2x`（nunif）。
  - 仅允许用户主动按需从 Hugging Face 自行下载、不得随包或默认转发（CC BY-NC-SA 4.0）：`muscgab/manga-ocr-charspot-small`、`charspot-nano`、`nar-small`。
- **Venire 工作区与反向集成约束**：
  - 所有需反补给 `HibernalGlow/rossi` 的 Rust 与 Flutter 改动一律落在 `vendor/rossi` 的 `venire` 分支；
  - Venire 侧通过 `pubspec.yaml` workspace 与 `core/rossi_rust` 软链直接消费 `vendor/rossi` 能力，不在 Venire 壳层另起一套平行实现；
  - 严格遵守 Rossi 现有约束：**绝不压缩/降低原图画质**，16 GB Apple Silicon Mac 保持低常驻内存。

## 3. 分阶段实施路线

### Phase 1：`rust/ocr_core` 轻量化与质量底座（本阶段优先落地）

1. **跨轴墨迹投影去振假名（`rust/ocr_core/src/ruby_trim.rs`）**：
   - `trim_ruby_bands`：沿跨轴（竖排 x / 横排 y）统计墨迹连续带，剥离正文带外侧宽度 `< 0.65×` 且墨迹量 `< 0.5×` 的注音带，自动适配黑字白底与反白台词。
   - `line_ink_thickness` & `drop_ruby_lines_by_ink`：对几何判定疑似注音的细列做像素级字宽（`< 0.7×`）与贴靠间距（`< 0.25×`）复核，避免误删正文短列。
2. **容器块让位与横排包含去重（`rust/ocr_core/src/group.rs`）**：
   - `drop_container_blocks`：当父块几何包含 $\ge 2$ 个已识别叶子块且叶子块覆盖父块面积/行面积 $\ge 75\%$ 时丢弃父块，消除叠框导致的擦字重影。
   - `suppress_contained_horizontal_blocks`：横排场景下，高分父块完整包含子块坐标且文本逐字包含时去重。
3. **CTC 识别器置信度与多字典格式（`rust/ocr_core/src/ctc_recognize.rs`）**：
   - 新增 `decode_ctc_greedy_scored` 与 `CtcRecognition`，输出每块吐字帧的最小 softmax 概率 `min_confidence`（供 Phase 2 低置信度 VLM 精修路由使用）。
   - `load_ctc_dict` 同时兼容纯文本字典（`Kellenok/PP-OCRv6_manga v0.3` `ppocrv6_dict.txt`）与 PaddleOCR YAML 字典（`inference.yml` `character_dict:`）。
4. **动态焦点改道页调度器（`rust/ocr_core/src/scheduler.rs`）**：
   - `OcrPageScheduler`：支持阅读中随时调用 `focus(page)` 将游标切至当前页，优先识别当前页并向后推进，末尾自动绕回补齐前页，每页恰好调度一次。
5. **后续 Phase 1 收尾接线**：
   - 在 `ocr_sessions.rs` / `api/ocr.rs` 接入 CTC 识别会话模式切换（42 MB 轻量默认档 vs 旧 `manga-ocr` 兼容档）与 RT-DETR 气泡检测模型支持，解锁移动端与低内存 Mac 常驻。

### Phase 2：翻译联动与 VLM 精修

1. **原图双语台词栏 / 气泡悬浮译文**：保留 OCR 块坐标与译文，新增不依赖 LaMa 擦字的轻量查看模式（桌面右侧本页台词栏 / 移动端底部大字条），支持原文与译文对照。
2. **低置信度 VLM 视觉精修**：复用现有 OpenAI-compatible 端点配置，对 `min_confidence < 0.75` 或可疑乱码块裁图批量重读，带几何容量校验、Dice 防串号校验与裁图 SHA-1 磁盘缓存。
3. **`.mokuro` 导入直通**：解析 `.mokuro` 块结构直接喂给 Rossi 翻译与擦字回填管线。

### Phase 3：文字感知 GPU 画质增强与阅读交互

1. **文字感知 Gamma 校正与超分融合**：在 `rust/gpu_present`（Metal / wgpu Shader）传入 OCR 文字块矩形数组，在 GPU 侧实时完成外扩 2 px + 羽化遮罩混合，无需 CPU 二次 JPEG 编解码，保持无损画质。
2. **气泡原位放大与分格聚焦导航**：基于 OCR 块与分格框实现桌面 `Ctrl` 悬停/双击原位放大（200%–300%）与逐格/逐气泡阅读游标。
3. **阅读体验细节补齐**：书级稀疏偏好覆盖、`zoomedEdgeTurn` 放大态防误翻页、多预设点击热区、`spreadOffset` 快捷切换、画面护眼滤镜与跳转历史栈。
