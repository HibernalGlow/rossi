# Spec Delta

## ADDED Requirements

### Requirement: 阅读器会话级临时强制超分开关
Rossi 阅读器 SHALL 提供仅驻留内存的会话级「允许强制超分」临时开关，在当前阅读会话跨页保持生效，用于无视自动超分的跳过条件（含分辨率阈值、条件超分跳过规则、1.1× 显示增益门控与 48 MP 输出上限），并在退出阅读会话时自动复位为关闭，不写入持久化设置。

#### Scenario: 强制超分在当前阅读会话跨页生效且不持久化
- **WHEN** 读者在阅读器内打开「允许强制超分」临时开关并继续翻页
- **THEN** 本地 GPU 呈现管线与在线图像管线 SHALL 对当前页及后续页面保持强制超分生效，且不得将开关状态写入持久化存储或覆盖书级/全局自动超分开关

#### Scenario: 强制超分绕过自动跳过与门控上限但保留非法尺寸保护
- **WHEN** 「允许强制超分」处于开启状态，且页面原本会被分辨率阈值、条件超分跳过规则、1.1× 显示增益门控或 48 MP 输出像素上限跳过
- **THEN** 超分调度 SHALL 绕过上述跳过判据并执行超分；若输入宽高或模型倍率非法（`<= 0`）仍 SHALL 返回非法尺寸跳过

#### Scenario: 启用或调整阈值后重新评估已跳过页面
- **WHEN** 当前页此前因阈值、条件或门控被标记为已跳过，随后读者开启「允许强制超分」或修改分辨率阈值
- **THEN** 控制器 SHALL 清除已跳过页面的旧状态与尝试次数上限并立即重新调度评估，而无需用户手动退出重开本书

#### Scenario: 退出阅读会话自动复位临时开关
- **WHEN** 读者离开阅读器并结束本地或全局阅读会话
- **THEN** 「允许强制超分」临时开关 SHALL 自动复位为关闭

#### Scenario: 强制开关不影响后台下载
- **WHEN** 当前阅读会话开启强制超分，同时后台正在处理其他书的下载
- **THEN** 后台下载 SHALL 继续遵循原有自动策略，切换到其他书时 SHALL 复位临时开关

### Requirement: 顶栏超分浮层与拓展面板就地调节自动超分设置
Rossi 阅读器顶栏超分状态入口 SHALL 在点击展开的实时浮层中提供「允许强制超分」临时开关及常用自动超分快捷设置（全局自动超分、分辨率阈值、条件超分），并提供「拓展面板」入口在宽屏（`>= 600dp`）展开非模态右侧抽屉、在窄屏（`< 600dp`）展开自适应弹层，无需跳转阅读设置即可原地调整完整超分配置。

#### Scenario: 在顶栏浮层内实时切换强制超分与自动超分参数
- **WHEN** 读者点击顶栏超分状态芯片展开详情浮层，并切换「允许强制超分」、全局「自动超分」、分辨率阈值或「条件超分」
- **THEN** 浮层与顶栏芯片 SHALL 保持实时同步反馈（无需先关闭重开浮层），并将自动超分、分辨率阈值与条件超分写入既有设置真源

#### Scenario: 强制超分开启期间显式提示临时状态
- **WHEN** 「允许强制超分」处于开启状态
- **THEN** 顶栏超分芯片与浮层 SHALL 显式展示临时强制状态提示，并将阈值区域标注为当前强制中已忽略

#### Scenario: 通过拓展面板在阅读画面旁打开完整超分配置
- **WHEN** 读者在顶栏超分浮层或溢出菜单点击「拓展面板」
- **THEN** 当视口宽度 `>= 600dp` 时阅读器 SHALL 打开无暗色模态遮罩的右侧非模态抽屉，当视口宽度 `< 600dp` 时 SHALL 打开自适应弹层，并在其中复用完整超分设置节与顶部临时强制超分开关

### Requirement: 顶栏超分入口融合为单胶囊复合开关
Rossi 阅读器顶栏超分状态入口 SHALL 融合为单颗 Yoin 改良 Expressive 胶囊控件（`VenireSwipeToggleCapsule`），移除独立电源段按钮，并将开关手势、详情展开与原图对比统一收敛于同一热区。

#### Scenario: 单击展开详情浮层且保留长按原图对比
- **WHEN** 读者左键单击或轻点顶栏超分胶囊，或按住长按该胶囊
- **THEN** 单击 SHALL 展开 `ReaderUpscaleDetailPopover` 实时详情浮层而不改变超分开关状态；长按 SHALL 触发按住对比原图并在松手后恢复

#### Scenario: 右键或方向滑动直接启停并同步复位强制态
- **WHEN** 读者在顶栏超分胶囊上点击鼠标右键，或在宽屏（`availableWidth >= 520`）左右滑动、在窄屏（`availableWidth < 520`）上下滑动超过提交阈值或速度阈值
- **THEN** 胶囊 SHALL 切换当前本书超分开关（窄屏竖滑不得与外层横向工具栏滚动冲突）；若关闭时处于临时强制超分状态，SHALL 同步复位临时强制态

#### Scenario: 动效档位降级与响应光效零过冲
- **WHEN** 顶栏宿主处于不同 `VenireMotionTier` 档位
- **THEN** 胶囊形变与填轨 SHALL 使用临界阻尼零过冲弹簧（超椭圆连续圆角）及瞬时桌面态层；`VenireMotionTier.off` 下 SHALL 不挂载 `AnimationController`、`Ticker` 或 `CustomPaint` 且保持全部交互可用；`standard` / `rich` 下顶栏挂载的 `VenireActionGlowLayer` SHALL 随开关真翻转发射 `shuffleOn` / `shuffleOff`  光效，只有 `rich` 追加点阵波纹反馈

### Requirement: 顶栏翻译入口复用单胶囊复合开关且展开浮层均提供即时主开关
Rossi 阅读器顶栏翻译入口（`ExpressiveTranslateToolbarChip`，本地与在线共用）SHALL 复用与超分一致的单颗 `VenireSwipeToggleCapsule` 复合开关并移除独立电源段按钮；单击展开详情浮层、右键或方向滑动启停当前页翻译、有可编辑译文时长按进入编辑。超分详情浮层（`ReaderUpscaleDetailPopover`）与翻译详情浮层（`ReaderTranslateDetailPopover`）的顶部状态头卡 SHALL 均提供与底层状态实时同步的 `M3ESwitch` 主开关，以便展开后无需滚动或关闭浮层即可即时切换。

#### Scenario: 顶栏翻译胶囊单击展开详情、右键或方向滑动启停、长按编辑译文
- **WHEN** 读者在顶栏翻译胶囊（本地或在线）上单击、点击鼠标右键、按方向滑动（`availableWidth >= 520` 左右滑、`availableWidth < 520` 上下滑）或长按
- **THEN** 单击 SHALL 展开 `ReaderTranslateDetailPopover` 而不触发翻译切换；右键或滑动超过阈值 SHALL 切换当前页翻译状态；存在可编辑译文时，长按 SHALL 触发 `onEditTranslation`

#### Scenario: 展开后的超分与翻译详情浮层均提供顶部即时主开关且不强行关闭浮层
- **WHEN** 读者展开 `ReaderUpscaleDetailPopover` 或 `ReaderTranslateDetailPopover`，并点击顶部状态头卡内的主 `M3ESwitch`（或翻译浮层底部的译本页/关译文快捷按钮）
- **THEN** 浮层 SHALL 立即调用对应开关回调、保持浮层不关闭并随实时状态监听同步更新开关态与状态文案（超分开启临时强制时主开关亦显示开启态）

#### Scenario: 翻译生成期间打开浮层并等待完成
- **WHEN** 读者在当前页正在生成译文时打开浮层，并在生成完成后直接操作主开关
- **THEN** 生成期间 SHALL 避免重复启动任务，生成完成后 SHALL 可以立即关闭本页译文，无需重新打开浮层

#### Scenario: 翻译胶囊动效档位降级与响应光效一致性
- **WHEN** 顶栏翻译胶囊处于 `VenireMotionTier.off` 或 `standard` / `rich` 档位
- **THEN** `VenireMotionTier.off` 下 SHALL 不挂载 `AnimationController`、`Ticker` 或 `CustomPaint` 且保持交互可用；`standard` / `rich` 下随开关真翻转接入顶栏 `VenireActionGlowLayer` 响应光效
