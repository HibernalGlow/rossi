# 设置与配置的云同步范围

> 对应代码：`lib/network/sync/sync_service.dart`（块表与合并）、
> `lib/network/sync/workspace_sync_codec.dart`（布局块编解码）、
> `lib/workspace/service/workspace_layout_bridge.dart`（布局落点）。
>
> 漫画数据（收藏 / 历史 / 文件夹 / 链接）那条链路不在本文 —— 见 `docs/sync_logic.md`。

## 1. 一句话口径

**同步的是「用户偏好」，不同步的是「这一秒的画面」与「这一台机器的事实」。**

这条线决定了后面每一个字段的去留，也是判断一个新字段该不该进块时唯一要问的问题。

## 2. 同步块一览

设置类的载荷是 `blocks`：一个块名 → `{updatedAt, data}` 的映射。
普通设置块**独立**做 Last-Write-Wins（比 `updatedAt`，谁新用谁）——比字段级合并好解释，
也避免了「两个字段来自两台设备」的中间态。

| 块 | 内容 | 落点 |
|----|------|------|
| `appearance` | 主题（dynamicColor / themeMode / AMOLED / seedColor / tweakcn）、语言与地区、开屏页、简繁转换 | `GlobalSettingState` 顶层字段 |
| `library` | 屏蔽词、图源选择、下载（并发 / 延时 / 重试 / 元数据）、追更与收藏联动、书架设置、**漫画卡片设置**、发现页标签条、**收藏 tag（含别名）**、**喜欢画师（名单 / 高亮开关 / 社团档）**、详情页阅读入口落点与操作栏材质 | 同上 |
| `reader` | 整个 `readSetting`（阅读模式、翻页、预载、双页、E-Ink、进度条、悬停揭示、**顶栏材质与蒙层不透明度**…） | `readSetting` 子对象 |
| `shell` | 启动落点（`startWithWorkspace`）、Impeller 强制、Android 保活 / 返回键退出、**桌面端透明标题栏**、**顶部导航栏整套**（`navigationSetting`：侧栏 / Dock 开关、窄屏阈值、两支各自的**主区清单**与**底部快捷区清单** —— 后者可空，`null` 与 `[]` 语义不同，见 ADR-0021） | 顶层字段 |
| `toast` | 提示条（位置 / 时长 / 尺寸 / 透明度 / 玻璃）与切换提示 | 顶层字段 |
| `fileManager` | 文件管理器卡片：主页键、启动落主页、记住视图状态、**写操作总开关** | `fileManagerSetting` 子对象（**不含 `homePath`**） |
| `operationBinding` | 操作绑定表、轮盘形状、绑定总开关（ADR-0015） | `operationBindingSetting` 子对象 |
| `workspace` | 工作台布局：呈现模式、泳道顺序 / 宽度 / 折叠 / 面板操作栏、**面板与卡片记账**（谁在哪个面板、次序、可见、展开）、每条泳道激活的面板、交互延时与唤出区 | `workspace_layout.json` |
| `libraryPresentation` | 各位置的展墙开关、主视觉、分区、不对称、面积依据、强调程度、递归统计、卡片宽高、间距、图片比例与标签权重 | SharedPreferences 的 `rossi.library.presentation.*`，**每个位置独立记时与合并** |
| `skwir` | 内嵌 Skwir、独立 Wulfperl 的可迁移设置和共用的手工数据 | 两份 `settings.toml` 和原生 `data.toml` |
| `plugins` | 插件信息与插件配置（独立开关 `syncPlugins`） | ObjectBox + 插件注册表 |

除插件块由 `syncSetting.syncPlugins` 单独控制外，以上各块随 `syncSetting.syncSettings` 同步。

### Skwir 与独立 Wulfperl

在桌面端 Venire 或 Rossi 中开启设置同步后，自动同步、普通上传和手动下载均通过已有的加密设置包合并 `blocks.skwir`。Wulfperl 无需启动或另配账号。移动端、无 Freya 租约的客户端和无桌面环境的服务端在正常合并时保留云端块。旧版客户端可能丢弃这一块，显式强制覆盖仍会替换整个云端包。

- 内嵌偏好在 `$FREYA_HOME/projects/skwir/settings.toml`（默认根为 `~/.freya`），独立偏好在系统配置目录的 `skwir/settings.toml`。界面、网格、泳道、阅读、插件开关和收藏镜像等设置按宿主、键分别记时，范围见 `rust/skwir_sync/src/schema.rs`。
- 系统数据目录的 `skwir/data.toml` 由两个宿主共用。首次同步读取已有置顶标签、互斥类别、标签颜色、已保存的查询和预设、文件收藏及按位置记住的排序。旧的 Freya `projects/skwir/data.toml` 和设置里残留的手工数据只补入从未见过的条目。macOS 上原生配置与数据都在 `~/Library/Application Support/skwir/`。
- 以清单内的条目为单位合并，排序单独保留。清单明确保存后，仅对上次见过、本次移除的条目记删除。缺文件、缺键或缺云端块不会清空清单。首次写回已有文件前，在同目录保留 `*.toml.before-rossi-sync`。同步记录在 Rossi 的 `config/sync/skwir-v1.json`。若已打开窗口尚未刷新，重新打开后读取。
- 收藏只带路径和收藏时间，目标文件、设备号、inode 留在本机。已保存查询可能含路径。窗口与历史、远端登录信息、标签翻译词典路径、索引、系统书签和文件旁注均不随此块传输。

### 展墙的按位置合并

`libraryPresentation.data.scopes` 的每一项是 `{updatedAt, presentation}`。首页各分类、
书签面板、历史面板、文件管理器、页面列表与发现页各图源列表沿用自己的 scope；
所有已有 scope 自动收集，后续新增位置无需往同步表逐项登记。文件管理器与其搜索
目前共用同一 scope，同步保持这一既有关系。

同位置采用完整偏好的 Last-Write-Wins，不同位置取并集；同毫秒冲突采用规范化内容
比较，保证两端收敛。时间来自设置实际保存，重复同步和远端应用不刷新它。
旧版已保存的偏好首次收集时补一次时间；没有保存过的默认值不上传。
旧云端缺块或缺位置、损坏记录都不清空本机。手动下载覆盖云端存在的位置，并保留
本机其他位置。同步写回存储后通知已打开的展墙，不同步展开条目或滚动位置。
展墙开关独立于底层列表样式的恢复；仅手动选择普通视图时关闭展墙，避免启动恢复
书签、历史和页面列表样式时将已保存的开启状态覆盖掉。

> **一处口径变更（2026-10-11）**：`favoriteArtistSetting`（喜欢画师）原在第 3 节
> 「显式不同步」那张表里，理由是「本地私有偏好，用户明确要求不出本机」。
> 该口径**已作废** —— 用户要求「喜欢的画师与收藏 tag」一起进云端备份。
> 判据没变，只是答案翻了：它问的仍是**「用户偏好」还是「这一台机器的事实」**，
> 而「喜欢谁」是偏好（换台设备不该重新喜欢一遍）。
> 与它成对的那条仍然成立：`appLockSetting`（开屏密码）是**安全**项，不进任何块。

### 2.1 三份「唯一真相」

这三个东西从前各写各的，是这一片最容易分叉的地方：

1. **块 → 顶层键**：`_settingsBlockKeys`。抽块（上传）与应用（下载）读同一张表。
   想同步一个新字段，只在表里加一个键。从前是两份手工列表，漏改一边的表现是
   「上传带上去了、下载回来却不生效」，而两边分开看都自洽。
2. **本机事实名单**：`_blockNestedKeyExclusions`（子对象内部的例外）与
   `_applySyncableBlocksToState` 里那段 `copyWith`（整字段的例外）。
3. **布局的取与放**：`WorkspaceSyncCodec`（纯函数，可 `dart run` 判据）+ `WorkspaceLayoutBridge`。

### 2.2 `reader` 块的载荷形状**冻结**

老版本直接拿整个 `readSetting` 对象当块数据（不是 `{'readSetting': {...}}`），
旧客户端下载时执行的是 `json['readSetting'] = <块数据>`。
把它「顺手统一」成顶层键映射，老客户端会把外层对象整个当成 `ReadSettingState`
—— **所有阅读设置静默读成默认值，且不报错**。所以它单独一条路，不并入块表。

## 3. 显式不同步的清单

每一条都写清理由，因为这些「不像偏好」的判断下一个人未必同意 ——
真要改的话，改的是这里，不是顺手加个键。

| 字段 / 数据 | 理由 |
|-------------|------|
| `customExportPath`、`fileManagerSetting.homePath` | 本机绝对路径。对方机器上不存在，同步过去只会得到「点了没反应」 |
| `windowWidth/Height/X/Y` | 窗口几何绑定本机屏幕尺寸与摆放 |
| `socks5ProxyEnabled`、`socks5Proxy`、`proxySetting` | 代理绑定网络环境（家里 / 公司）。同步过去会让另一台设备走一条连不通的代理而**上不了网** —— 「少同步一项」比「沉默地断网」好得多 |
| `appLockSetting`（开屏密码 / PIN） | 安全。**收藏 tag 与喜欢画师名单都不在这一档**：前者一直是跨端偏好（走 `library` 块），后者 2026-10-11 改判为跨端偏好、同块（见第 2 节那条口径变更） |
| `cacheSetting`、`needCleanCache` | 缓存是本机的 |
| `enableMemoryDebug`、`blockRustHttpRequests`、`logAddress`、`showLayoutOverflowStripes` | 调试开关（最后一条是「黄黑溢出条纹画不画」：本机的调试观感，不是跨端偏好） |
| `syncSetting` 自身 | 否则会把「对方的 WebDAV 地址与凭据」写到自己头上，两台设备互相顶 |
| `themeInitState`、`compatibleVersion` | 内部记账，不是偏好 |
| 实时滚动偏移、瞬态边缘揭示、当前在读的那一本 | 见 `WorkspaceLayoutSnapshot` 的「什么刻意不进」 |
| `workspace` 块里的 `activeLaneId`、四个 `edge*Open` | 同步它等于「B 机一启动，抽屉自己全拉开了 / 交互跳到别的泳道」 |
| 阅读位置 / 视频播放进度 | 属**阅读历史**，不是布局偏好；漫画那边的历史同步已覆盖 |
| 字体路径（`font_profile`）、超分引擎与模型 revision（`real_sr_settings`） | 各自独立键值存储，且**平台专属**：字体路径是本机绝对路径，`realsr_apple_engine` 只在 iOS/macOS 有意义，`realsr_mimage_revision_*` 是模型缓存版本号。要纳入得先给它们各自定语义，不是「搬过去就行」 |

## 4. `workspace` 块的三个特殊之处

### 4.1 数据源不在 `GlobalSettingState`

布局的真相是磁盘上的 `workspace_layout.json`（工作台在场时是活的 cubit）。
所以它**不参与** `_applySyncableBlocksToState` 那次「把块平铺回状态」，
而是自己走读文件 / 改写文件：`WorkspaceSyncCodec.decode(data, base: 本机那份)`
→ `WorkspaceLayoutBridge.apply`。

`decode` 的方向是「拿云端覆盖本机」而不是「从零构造」，于是本机独有的字段
（`activeLaneId`、四个抽屉开关）天然存活 —— 但**四个抽屉开关必须显式写回**：
`WorkspaceLayoutConfig.fromJson` 对缺失项一律取 `false`，而云端不带这四个键，
不写回就是「每同步一次，四个抽屉全被合上」。

### 4.2 本机是出厂值时，`updatedAt` 写 0

其余块第一次同步时，本地块的时间戳取「现在」，于是**本机说了算**。
布局不能照抄这条：一台新装设备、或者一台从没打开过工作台的手机，手上那份布局
**就是出厂值**；给它现在的时间戳，它就会在一轮自动同步里把云端那套精心摆好的
泳道 / 面板 / 卡片冲掉，而用户事后无从解释（他什么都没动过）。

所以 `_resolveWorkspaceBlockUpdatedAt` 多了一条：

- 本机没有这一块的 meta（从没同步过它）+ 本机那份**等于出厂值** ⇒ `updatedAt = 0`
  （谁都比它大 ⇒ 云端赢）；
- 本机没有 meta + 本机那份与出厂**不同**（先摆好布局、后打开同步开关）⇒ 现在（本机赢）；
- 有 meta 且内容哈希没变 ⇒ 沿用原来的时间（**不能**让它退回「现在」，
  否则这台设备永远赢、另一台的修改永远进不来）。

还有一条与时间戳无关、但同样重要的：**读不到布局时整块不带**。
`WorkspaceLayoutBridge.readIfAvailable` 读不到就返回 `null`（而不是兜出厂值），
于是「本机还没存过布局」与「拿不到数据目录 / 读盘失败」都表现为「这块不存在」。
用 `read()` 那个兜底会把出厂值当成本机布局传上去 —— 一次读盘失败就冲掉对方
设备上真正的那套布局，而用户看不到任何提示。顺带的好处：新装设备第一次同步
就直接采纳云端那套，而不是先上传一份出厂值。

> **遗留**：其余几块仍是老口径（第一次同步 = 本机赢）。在新装设备上打开同步开关，
> 会用本机的默认值覆盖云端那套配置。这是既有行为，未在本轮改动
> —— 改动它等于改已发布块的语义，需要单独一轮。

### 4.3 工作台在场时必须改活的 cubit

直接写盘会被 `WorkspaceLayoutPersistence` 的去抖落盘覆盖回去，
现象是「同步说明明成功了，界面纹丝不动，一秒后连文件也回去了」。
这条收在 `WorkspaceLayoutBridge.apply`（与「设置 → 布局」同一个口子）。

### 4.4 触屏只丢「几何」那一半（2026-10-03）

`workspace` 块**照旧整块上传**，改的是**接收侧**：
`WorkspaceSyncCodec.decode(..., adoptDesktopGeometry: hasHoverPointer)`
（判据与 `WorkspacePointerMode` 同源 —— 「这台设备有没有悬停指针」，不是「名字带不带 desk」）。

触屏上**不采纳**：`mode`、泳道顺序、每条泳道的宽度（绝对像素与视口比例都算）与它的
上下限、`soloLaneId`、`interaction.revealZones`。
**照旧采纳**：面板与卡片记账、每条泳道的激活面板、折叠态、面板操作栏摆放、其余交互偏好。

- **为什么不干脆「手机整块不采纳」**：「哪个面板停在哪条泳道、次序、展开没有」是
  用户想怎么组织内容，跨端成立；「这条栏 411.5px」是**那一台机器的屏幕上放得下多宽**。
  第 1 节那条线就是为这一刀画的。
- **为什么 `soloLaneId` 算几何**：独占生效的结果是其余泳道被推出视口，而把它们呼回来的
  那条路是边缘悬停（ADR-0014 决定 5）。手机上采纳它 =「进得去出不来」，
  与 ADR-0012 第 12 条修掉的那次是同一类缺陷，不是同一档审美问题。
- **为什么折叠态不算几何**：折叠是「这条泳道我不要」的意图，跟屏幕上放得下多宽无关。
- **判据**：`dart run test/network/sync/workspace_sync_codec_check.dart` 第 8 节。
  成对写：`adopt=true` 那一档必须证明云端几何**真的进得来**，否则「留在本机」那组
  断言在「整块被跳过」的实现下照样绿（本文第 5 节那条老教训的同一形状）。
  变异验证：`if (!adoptDesktopGeometry)` 改成 `if (false)` ⇒ 判据变红（实测，exit 255）。

## 5. 判据

```bash
# 布局块编解码（纯 Dart，不依赖 flutter_tester / 文件系统）
dart run test/network/sync/workspace_sync_codec_check.dart

# 块表范围、homePath 排除、操作绑定往返、布局时间戳判定
env -u HTTP_PROXY -u HTTPS_PROXY flutter test test/network/sync/settings_sync_block_test.dart
```

判据刻意分两层：能抽成纯函数的一律抽走（布局编解码、时间戳判定），
因为这两处错了**都不会报错**，只会「东西没同步过去」或「东西被同步没了」。

## 6. 加一个新字段的清单

1. 问「这是偏好还是这一台机器的事实」。是后者 ⇒ 进第 3 节那张表，到此为止。
2. 是偏好 ⇒ 在 `_settingsBlockKeys` 对应块里加一个**顶层键**
   （子对象内部要剔掉某项，额外登记 `_blockNestedKeyExclusions`）。
3. 若这个字段还住在别处（另一个文件 / 另一个键值存储），先想清楚它的
   「缺失 / 坏值」各自退化成什么，再照 `WorkspaceSyncCodec` 的样子写一层编解码。
4. 在 `test/network/sync/` 里补两条判据：**该带的带走了**、**不该带的没带**。
