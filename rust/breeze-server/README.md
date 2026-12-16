# breeze-server

> [!NOTE]
> **开发状态：暂停推进**
>
> 因精力问题，后端服务（`breeze-server`）、Web 瘦客户端及完整 C/S 模式目前暂停推进，暂不继续开发新特性或跟进维护；现有代码与测试保留在仓库中供参考。

Breeze 的**单用户、无鉴权**后端服务：复用 `../breeze-core`（同一套 SQLite 存储层与
QuickJS 插件运行时），把插件调用、图片下载、下载库与用户数据以 HTTP + WebSocket 暴露给
C/S 原生客户端和 Web 瘦客户端。

> 没有账号体系、没有 token，**不要直接暴露到公网**。默认监听 `0.0.0.0:8080`，
> 仅适合本机或可信局域网。

## 启动

```bash
cd rust
cargo run -p breeze-server -- --host 0.0.0.0 --port 8080 --data-dir ./breeze_data
```

| 参数 | 环境变量 | 默认值 | 说明 |
|------|----------|--------|------|
| `--host` | `BREEZE_HOST` | `0.0.0.0` | 监听地址（必须是 IP） |
| `--port` | `BREEZE_PORT` | `8080` | 监听端口 |
| `--data-dir` | `BREEZE_DATA_DIR` | `./breeze_data` | 数据目录 |

启动时：

1. 建目录 → 打开 `<data-dir>/breeze.sqlite3`（与 App 相同的 v3 schema，`PRAGMA user_version = 3`）；
2. 首次启动把内置插件（Bika / 禁漫）写入 `PluginInfo` + `PluginScript`；
3. 注册 QJS 宿主路由 + 无 GUI 的默认宿主工具（`dart.getAppVersion` / `dart.getLocaleInfo` / `flutter.showToast`）；
4. 打开 CORS（来源放开、不携带凭据），供 Web 客户端跨域调用。

下载资产目录：`<data-dir>/downloads`，布局与 App 的 `DownloadAssetStore` 一致：

```text
downloads/f_<hash(source)>/f_<hash(comicId)>/f_<hash(chapterId)>/f_<hash(assetKey)>
```

`hash` 是 `xxh3_128` 的十进制表示（`encode_path`），因此插件返回的任何外部值都不会
直接进入路径。

## API

全部端点位于 `/api/v1` 下。所有错误都用统一结构返回：

```json
{ "error": { "code": 404, "message": "..." } }
```

### 跨域（CORS）与浏览器客户端

Web 瘦客户端（Flutter Web / WASM）与 `:8080` 不同源，浏览器会强制检查 CORS。
服务端的行为（实现见 `src/routes/mod.rs` 的 `cors()`）：

| 项 | 值 | 说明 |
|----|----|------|
| `Access-Control-Allow-Origin` | `*` | 所有 HTTP 响应都带，**包括** `4xx` / `5xx`、`405`、404 fallback 与 `304` |
| `Access-Control-Allow-Methods` | `GET, HEAD, POST, PUT, PATCH, DELETE` | 显式列举（不用 `*`，部分 WebView 不认通配符） |
| `Access-Control-Allow-Headers` | 回显 `Access-Control-Request-Headers` | 客户端可自带 `Content-Type` / `If-None-Match` 等头，无需服务端白名单 |
| `Access-Control-Expose-Headers` | `ETag`, `Content-Disposition` | 否则 JS 读不到资产 `ETag`（304 缓存）与导出文件名 |
| `Access-Control-Max-Age` | `7200` | 预检结果缓存 2 小时（Chrome 上限），省掉每个 JSON 请求的一次往返 |

`OPTIONS` 预检由中间件直接短路返回 `200`（空 body），不进路由匹配，所以未注册路径
上的预检也是成功响应；真正的请求再返回 `404` / `405`，并且照样带 CORS 头。

不启用 `Access-Control-Allow-Credentials`：服务端没有账号体系，浏览器也不会带 Cookie，
而 `Allow-Origin: *` 与凭据本身就互斥。

**WebSocket**：浏览器不按 CORS 规则校验 WS 握手（它只发 `Origin`，不做预检），
服务端也不做同源校验、没有 Origin 白名单 —— 与「单用户、可信局域网」的定位一致。
带 `Origin` 的跨源升级由 `tests/cors.rs` 覆盖。

**浏览器下载**：导出端点返回 `Content-Disposition: attachment; filename="<ASCII 兜底>";
filename*=UTF-8''<百分号编码原名>`。漫画标题常是中文，只给 `filename=` 时浏览器会退化成
按 URL 最后一段（`export`）命名；带 `filename*` 的浏览器优先用 UTF-8 名字。

### 健康与自省

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/health` | 版本、schema 版本、运行时长、数据目录 |
| GET | `/api/v1/collections` | 用户数据表清单（字段白名单 / 是否软删除） |

### 插件与在线代理

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/plugins?includeDeleted=` | 插件元数据列表（不含脚本正文） |
| POST | `/api/v1/plugins/install` | `{uuid, name?, version?, script, revision?, debug?, debugUrl?}` |
| PATCH | `/api/v1/plugins/{uuid}` | `{isEnabled?, debug?, debugUrl?, sortOrder?, name?, version?, script?}` |
| DELETE | `/api/v1/plugins/{uuid}` | 软删除（墓碑）+ 释放 runtime |
| GET | `/api/v1/plugins/{uuid}/config` | 插件配置对象 |
| PUT | `/api/v1/plugins/{uuid}/config` | 覆盖配置对象（`{config:{...}}` 或裸对象） |
| POST | `/api/v1/plugins/{uuid}/call` | `{fnPath, args, runtimeName?}`；首次调用会懒安装 bundle 并跑 `init` |
| GET | `/api/v1/plugins/{uuid}/image?url=&deobfuscate=&timeoutMs=` | 代理拉图（默认对禁漫插件反混淆） |
| POST | `/api/v1/plugins/{uuid}/image` | 同上，参数在 body |

`call` 的返回值：插件返回 JSON 时是 `{source, fnPath, data}`；返回二进制
（`Uint8Array`）时直接透传 `application/octet-stream`。

### 插件远端抓取代理

C/S 模式（Web 瘦客户端与原生 App server 模式）下插件列表、插件资源与更新清单都由
**服务端**去拉：客户端不直连 GitHub / CDN，第三方 CORS 问题因此消失，而服务端的
HTTP / SOCKS5 代理、DoH 与 TLS 设置对插件抓取同样生效。所有出站请求都走
`services/plugin_fetch.rs`，它与插件运行时共用 `current_http_client_config()`
（`allow_private_network = false` 时拒绝内网 / 保留地址，与插件 `fetch` 的拦截语义一致）。

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/v1/plugins/fetch-url` | `{url, urls?, headers?, timeoutMs?, acceptErrorStatus?}` → `{url, status, ok, contentType, contentEncoding, brotliDecoded, text}` |
| GET | `/api/v1/plugins/cloud-list?sourceUrl=` | 云端插件列表原文（`payload`）；不带 `sourceUrl` 时走完整降级链 |
| POST | `/api/v1/plugins/check-update` | `{npmName?, updateUrl?}` → `{version, channel, url}` |
| POST | `/api/v1/plugins/inspect` | `{script}` → `{info}`（服务端跑一次 `getInfo`） |

- `fetch-url` 按 `url` → `urls` 的顺序尝试候选，返回**第一个 2xx 且非空**的结果；
  `acceptErrorStatus=true` 时非 2xx 也原样返回状态码与正文，供调用方按状态码降级
  （GitHub Release 的 `404` / `403` 限流判定需要读错误正文）。只允许 `http` / `https`，
  其它协议 `400`。
- `.cjs.br` 这类 brotli 资源由服务端解压（`brotliDecoded: true`），浏览器不需要 brotli 能力；
  解压失败时退回原文并保持 `brotliDecoded: false`。
- `cloud-list` 的降级顺序与客户端一致：自建接口 → 版本指针 + GitHub CDN 镜像 → 直链候选
  （GitHub 地址自动套 gh-proxy 加速）。返回原文，客户端自己 `jsonDecode`。
- `check-update`：`npmName` 走 npmmirror → jsdelivr → npmjs 的 latest 链；否则抓 `updateUrl`
  的 release（GitHub API 自动套 gh-proxy 并回退直连），错误文案与客户端
  `fetchReleaseData` 一致（`HTTP <code> <message>`、`GitHub API 限流`）。
- `inspect` 用一次性 runtime 跑 `getInfo`，不落库、不常驻：Web 端没有本地 QJS，
  安装 / 更新插件时解析 uuid 与版本只能由服务端代跑。

**调试 bundle**：`debug = true` 且填了 `debugUrl` 的插件，运行时用服务端抓到的远端脚本
（`services/plugin_runtime.rs::resolve_bundle`），拉取失败或内容为空时回退数据库里的脚本；
`PATCH` 改 `debug` / `debugUrl` 会释放 runtime，下一次调用立刻按新地址重新加载。

### 服务端存储

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/storage/stats` | `{cacheBytes, downloadsBytes, databaseBytes, totalBytes}` |
| POST | `/api/v1/storage/clear-cache` | 清空缓存类目录 → `{clearedBytes, remainingCacheBytes}` |

统计与删除都在 `tokio::task::spawn_blocking` 里做，不阻塞事件循环。`cacheBytes` 覆盖
`<data-dir>/cache` 与 `<data-dir>/temp`；`databaseBytes` 含 SQLite 的 `-wal` / `-shm`。
清理只删这两个缓存目录里的条目（目录本身保留），**不会**动 `<data-dir>/downloads`
的下载资产，也不会动数据库文件。

### 运行时网络

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/runtime/network` | 当前代理 / DoH / TLS / 内网放行 / 请求阻断 |
| PUT | `/api/v1/runtime/network` | 局部覆盖，只改请求里出现的字段；立刻落库 |

配置持久化在服务端 SQLite 的 `app_meta`（键 `server.network_config`），
`AppState::new` 启动时读回并应用，所以重启 `breeze-server` 不会丢代理 / DoH /
TLS 设置。写入顺序是「先应用到全局 HTTP 客户端，成功后再落库」。

```json
{
  "proxy": "http://127.0.0.1:7890",
  "socks5Proxy": "",
  "dohEnabled": false,
  "dohProviders": [],
  "tlsVerify": false,
  "allowPrivateNetwork": true,
  "requestsBlocked": false
}
```

### 下载库与资产

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/downloads/comics?limit=&offset=` | 轻量列表（不含 `chapters` / `detailJson`） |
| GET | `/api/v1/downloads/comics/{source}/{comicId}` | 详情 + 章节摘要 |
| GET | `/api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}` | 章节分页 + `assetUrl` |
| DELETE | `/api/v1/downloads/comics/{source}/{comicId}` | 软删除记录 + 清理目录 |
| DELETE | `/api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}` | 删除单章 + 清理目录 |
| GET | `/api/v1/downloads/assets?source=&comicId=&chapterId=&path=` | 图片字节，带 `Content-Type` / `ETag` / `Cache-Control: immutable` |
| GET | `/api/v1/downloads/comics/{source}/{comicId}/export?format=zip\|cbz&chapters=a,b` | **流式** Store 模式 ZIP/CBZ（不落临时文件） |

`assetUrl` 形如
`/api/v1/downloads/assets?source=…&comicId=…&chapterId=…&path=…`，可直接给 `<img src>`。
重复请求可带 `ETag` 查询参数或 `If-None-Match` 头，命中返回 `304`。

导出包里包含 `metadata.json`、`chapters.json` 以及
`<序号> - <章节标题>/<页序号>.<扩展名>` 的图片，全部 `Store`（不二次压缩）。

### 下载队列

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/downloads/tasks` | 全部任务（内存队列） |
| POST | `/api/v1/downloads/tasks` | `{source, comicId, title?, chapters?, deobfuscate?, imageTimeoutMs?}` → `202` |
| POST | `/api/v1/downloads/tasks/{taskKey}/cancel` | 请求取消（运行中会在下一页检查点退出） |
| POST | `/api/v1/downloads/tasks/{taskKey}/retry` | 重新入队 |
| DELETE | `/api/v1/downloads/tasks/{taskKey}` | 从队列移除（仅限已结束任务） |

`taskKey` = `{source}:{comicId}`（非路径安全字符替换为 `_`）。同一本漫画只有一个任务：
重复 `POST` 时若任务仍在**排队**，新请求的 `chapters` 会并进原任务（任一侧为空表示整本，
不参与合并）；任务已**运行**时直接返回既有任务，客户端要追加章节需要先取消再重新入队。

worker 串行执行：
调 `getComicDetail` → `getChapter` → `fetchImageBytes` 逐页下载（禁漫插件自动反混淆）
→ 原子写盘 → 提交 `UnifiedComicDownload`。

### 实时事件（WebSocket）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET (WS) | `/api/v1/ws` | WebSocket 订阅：`hello` / `download.task` / `download.progress` / `db.change` / `sync.started` / `sync.succeeded` / `sync.failed` / `pong` |

连接建立后首帧推送 `hello`，之后按 `{"kind","at","data"}` 推送实时事件；客户端可发送 `{"type":"ping"}` 或 `{"type":"subscribe","kinds":[...]}` 过滤订阅。`db.change` 来自 SQLite 的 `update_hook`（`ChangeBus`），`data.tables` 是本次提交写过的表名，可用于让客户端与 Web 端精准失效缓存。

同步事件（客户端据此刷新追更 / 插件 / 全局设置，并在 `syncNotify` 打开时提示）：

```json
{ "kind": "sync.started",   "data": { "mode": "auto", "manual": false } }
{ "kind": "sync.succeeded", "data": { "mode": "auto", "manual": true, "summary": { "comicUploaded": true } } }
{ "kind": "sync.failed",    "data": { "mode": "auto", "manual": false, "error": "...", "decryptionFailed": false } }
```

### 云同步

同步在**服务端**执行：客户端只查状态、触发动作，WebDAV / S3 的加解密与合并都由
服务端完成（因此代理 / DoH / TLS 与自签证书设置对同步同样生效）。

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/sync/status` | `{status: {...}}`：运行中 / 最近结果 / 设备 ID / 是否已配置 / 自动同步间隔 |
| POST | `/api/v1/sync/run` | `{mode?, syncSettings?, syncPlugins?}` → `{status, summary}` |

`mode` 取 `auto`（下拉 → 合并 → 上传，缺省）/ `upload`（本地覆盖云端，设置与插件仍合并）/
`forceUpload`（跳过解密预检，直接以服务端为准覆盖云端）/ `download`（只下拉合并）/
`test`（只做连接测试，不改状态）。`syncSettings` / `syncPlugins` 是针对本次调用的覆盖，
不传则用 `UserSetting.globalSettingData.syncSetting` 里保存的开关。

```json
{
  "status": {
    "running": false,
    "lastStatus": "succeeded",
    "lastError": null,
    "lastSyncedAt": 1700000000000,
    "lastMode": "auto",
    "deviceId": "…",
    "configured": true,
    "autoSync": true,
    "intervalSeconds": 600,
    "service": "webdav",
    "syncSettings": true,
    "syncPlugins": false
  },
  "summary": { "comicUploaded": true, "comicMergedRecords": 12 }
}
```

失败时错误体额外带 `error.reason`，客户端按它分支而不是匹配文案：

| 状态码 | `error.reason` | 场景 |
|--------|----------------|------|
| `409` | `sync_decryption_failed` | 云端数据无法用当前密钥解密（提示改用 `forceUpload`） |
| `409` | `sync_already_running` | 已有同步在跑（同一时刻只允许一次） |
| `400` | `sync_not_configured` | 未选服务或没填凭据 |
| `400` | — | `mode` 非法（可用值在报错信息里列出） |

设备 ID 与设置块元数据持久化在 `app_meta`（`server.sync_device_id` /
`server.sync_settings_block_meta_v3` / `server.sync_last_status`），所以重启不会换设备身份、
也不会丢「最近一次同步」。后台排期器按 `syncSetting.syncInterval*` 循环（下限 5 秒），
`UserSetting` 变更会立刻重排；未配置或关掉自动同步时只等设置变更事件，不做轮询。

### 数据备份

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/v1/backup/export?includeDownloads=` | 整库 JSON 附件（`Content-Disposition`，浏览器跨域也能读到文件名） |
| POST | `/api/v1/backup/import?restoreDownloads=` | 请求体是备份 JSON，单个事务内清库 + 恢复 |

导出的备份体形如：

```json
{
  "version": "0.1.0",
  "exportedAt": "2024-01-01T00:00:00.000Z",
  "includeDownloads": true,
  "objectbox": { "unifiedComicFavorite": [], "userSetting": [], "...": [] }
}
```

导入端接受完整信封，也接受「只有 `objectbox` 内层内容」的裸对象，方便直接吃旧备份；
`includeDownloads` / `restoreDownloads` 控制是否带上（恢复）下载库目录结构。恢复前会校验
JSON 形态（`objectbox` 不是对象、既没有 `objectbox` 也没有任何已知表键时 `400`），失败时保留
导入前的数据。返回 `{restored, restoreDownloads, restoredGlobalSetting}`，其中
`restoredGlobalSetting` 为真表示备份里带了全局设置并已在服务端生效，客户端应重新拉取设置。

### 用户数据

十张表形状一致，共用一对端点：

```text
GET    /api/v1/{collection}?includeDeleted=&all=&limit=&offset=
GET    /api/v1/{collection}/{key}
PUT    /api/v1/{collection}/{key}     返回 201（新建）/ 200（更新）
DELETE /api/v1/{collection}/{key}
```

| `{collection}` | 表 | 主键 | 删除语义 |
|----------------|----|------|----------|
| `favorites` | `UnifiedComicFavorite` | `uniqueKey` | 软删除 + 清展示字段 |
| `histories` | `UnifiedComicHistory` | `uniqueKey` | 软删除 + 清展示字段 |
| `folders` | `ComicFolder` | `uniqueKey` | 写 `deletedAt` |
| `links` | `ComicLink` | `uniqueKey` | 写 `deletedAt` |
| `follows` | `ComicFollow` | `uniqueKey` | 软删除 |
| `read-preferences` | `ComicReadPreference` | `uniqueKey` | 软删除 |
| `read-chapters` | `ComicReadChapter` | `uniqueKey` | 物理删除（无墓碑列） |
| `search-bookmarks` | `SearchBookmark` | `uniqueKey` | 物理删除（无墓碑列） |
| `search-subscriptions` | `SearchSubscription` | `uniqueKey` | 软删除 |
| `settings` | `UserSetting` | `id` | 物理删除 |

写入的列名必须在白名单内（见 `/api/v1/collections`），未知列直接 `400`，避免拼写错误
被静默忽略，也避免 SQL 注入。

## 代码结构

```text
src/
├── main.rs                  # 参数解析 + 启动 + 优雅退出
├── lib.rs                   # 模块导出与 app(state)
├── config.rs                # CLI / 环境变量 / 默认值 / 路径
├── state.rs                 # AppState：db + plugins + downloads + events
├── error.rs                 # ApiError → 统一 JSON 错误
├── events.rs                # 广播总线 + ChangeBus 桥接
├── db/
│   ├── mod.rs               # Db：打开、迁移、JSON 参数化读写
│   ├── plugins.rs           # PluginInfo / PluginScript / PluginConfig
│   ├── downloads.rs         # UnifiedComicDownload 与 chapters JSON
│   └── userdata.rs          # 十张表的 TableSpec + 通用读写
├── services/
│   ├── plugin_runtime.rs    # 懒安装 bundle / init / call / fetchImage / debugUrl
│   ├── plugin_fetch.rs      # 插件远端抓取（云列表 / 资源 / npm / release）
│   ├── storage.rs           # 服务端存储统计与缓存清理
│   ├── download_worker.rs   # 内存队列 + worker + 进度事件
│   ├── sync_service.rs      # 设备 ID / 块元数据 / 同步执行 / 状态机 / 自动排期
│   ├── export.rs            # 流式 ZIP/CBZ
│   └── image.rs             # 魔数嗅探 Content-Type
└── routes/                  # health / plugins / plugin_proxy / storage / runtime /
                             # downloads / events / sync / backup / userdata
```

`../breeze-core/src` 里与同步相关的部分：

```text
webdav/          # WebDAV 客户端（自签证书、代理、DoH 走统一 HTTP 栈）
sync/            # 同步协议：codec（加密 / 块元数据）、paths、remote、s3、settings、
                 # plugins、comic 与 tests；server 与 App 共用同一套实现
```

## 测试

```bash
cd rust
cargo test -p breeze-server     # 单元 + 集成（含本地 mock 图源、ZIP 校验、路径穿越拒绝）
cargo test -p breeze-core       # 内核：schema 初始化与迁移、路径编码、QJS
```

集成测试用 `tower::ServiceExt::oneshot` 在进程内调用路由（不起端口），下载链路的
mock 图源用临时 axum 监听器；导出结果用 `zip::ZipArchive` 校验。
`tests/plugin_proxy_storage.rs` 用临时 axum 监听器冒充远端 CDN / npm registry，
覆盖抓取代理、候选降级、brotli 解压、内网拦截、`getInfo` 解析、`debugUrl` 优先
与存储统计 / 缓存清理，全程不访问公网。
