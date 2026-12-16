//! 路由装配。
//!
//! 注：因精力问题，`breeze-server` 与 Web / C/S 模式目前暂停推进，现有代码暂作保留。
//!
//! 所有业务端点都在 `/api/v1` 下。这是单用户、无鉴权的本地/局域网服务，
//! 浏览器 Web 瘦客户端（WASM）与它是跨源的，因此 CORS 策略是「来源放开、
//! 不携带凭据」：
//!
//! - `Access-Control-Allow-Origin: *`：任何来源都能直连，但没有凭据，
//!   所以也不能开 `allow_credentials`（`*` 与凭据互斥）；
//! - 预检 `OPTIONS` 由 `CorsLayer` 直接短路返回成功（不进路由匹配），
//!   因此 404 / 405 路径上的预检同样能通过；
//! - `Access-Control-Expose-Headers` 暴露 `ETag`（资产缓存 / 304）与
//!   `Content-Disposition`（导出文件名），否则浏览器里读不到这两个头。
//!
//! WebSocket 升级（`/api/v1/ws`）不做同源校验：浏览器不按 CORS 规则检查 WS
//! 握手，服务端也没有 Origin 白名单（与「可信局域网、无鉴权」的定位一致）。

pub mod backup;
pub mod downloads;
pub mod events;
pub mod health;
pub mod plugin_proxy;
pub mod plugins;
pub mod runtime;
pub mod storage;
pub mod sync;
pub mod userdata;

use std::time::Duration;

use axum::Router;
use axum::http::{Method, header};
use axum::routing::{delete, get, patch, post};
use serde_json::json;
use tower_http::cors::{AllowHeaders, Any, CorsLayer};
use tower_http::trace::TraceLayer;

use crate::state::AppState;

/// 预检结果缓存时长（Chrome 的上限是 2 小时）。
///
/// 不设的话每个 JSON `POST`/`PUT`/`DELETE` 前面都要多一次预检往返。
const PREFLIGHT_MAX_AGE: Duration = Duration::from_secs(2 * 60 * 60);

/// 构造完整路由。
pub fn router(state: AppState) -> Router {
    let api = Router::new()
        .route("/api/v1/health", get(health::health))
        // 插件与在线代理
        .route("/api/v1/plugins", get(plugins::list))
        .route("/api/v1/plugins/install", post(plugins::install))
        .route(
            "/api/v1/plugins/{uuid}",
            patch(plugins::patch).delete(plugins::delete),
        )
        .route(
            "/api/v1/plugins/{uuid}/config",
            get(plugins::get_config).put(plugins::put_config),
        )
        .route("/api/v1/plugins/{uuid}/call", post(plugins::call))
        .route(
            "/api/v1/plugins/{uuid}/image",
            get(plugins::image_get).post(plugins::image_post),
        )
        // 插件远端抓取代理（C/S 模式下客户端不直连第三方）
        .route("/api/v1/plugins/fetch-url", post(plugin_proxy::fetch_url))
        .route("/api/v1/plugins/cloud-list", get(plugin_proxy::cloud_list))
        .route(
            "/api/v1/plugins/check-update",
            post(plugin_proxy::check_update),
        )
        .route("/api/v1/plugins/inspect", post(plugin_proxy::inspect))
        // 服务端存储统计与缓存清理
        .route("/api/v1/storage/stats", get(storage::stats))
        .route("/api/v1/storage/clear-cache", post(storage::clear_cache))
        // 运行时网络配置
        .route(
            "/api/v1/runtime/network",
            get(runtime::get_network).put(runtime::put_network),
        )
        // 下载库
        .route("/api/v1/downloads/comics", get(downloads::list_comics))
        .route(
            "/api/v1/downloads/comics/{source}/{comic_id}",
            get(downloads::get_comic).delete(downloads::delete_comic),
        )
        .route(
            "/api/v1/downloads/comics/{source}/{comic_id}/chapters/{chapter_key}",
            get(downloads::get_chapter).delete(downloads::delete_chapter),
        )
        .route(
            "/api/v1/downloads/comics/{source}/{comic_id}/export",
            get(downloads::export_comic),
        )
        .route("/api/v1/downloads/assets", get(downloads::asset))
        // 下载队列
        .route(
            "/api/v1/downloads/tasks",
            get(downloads::list_tasks).post(downloads::create_task),
        )
        .route(
            "/api/v1/downloads/tasks/{task_key}",
            delete(downloads::delete_task),
        )
        .route(
            "/api/v1/downloads/tasks/{task_key}/cancel",
            post(downloads::cancel_task),
        )
        .route(
            "/api/v1/downloads/tasks/{task_key}/retry",
            post(downloads::retry_task),
        )
        // 云同步（C/S 模式下由服务端执行 WebDAV / S3 同步）
        .route("/api/v1/sync/status", get(sync::status))
        .route("/api/v1/sync/run", post(sync::run))
        // 数据备份导出 / 导入
        .route("/api/v1/backup/export", get(backup::export))
        .route("/api/v1/backup/import", post(backup::import))
        // 实时事件（WebSocket 订阅）
        .route("/api/v1/ws", get(events::ws))
        // 用户数据：静态路由优先于 `{collection}`，不会互相抢
        .route("/api/v1/collections", get(collections))
        .route("/api/v1/{collection}", get(userdata::list))
        .route(
            "/api/v1/{collection}/{key}",
            get(userdata::get)
                .put(userdata::upsert)
                .delete(userdata::delete),
        );

    api.with_state(state)
        .layer(cors())
        .layer(TraceLayer::new_for_http())
}

/// 表清单（便于 Web 客户端自省）。
async fn collections() -> axum::Json<serde_json::Value> {
    axum::Json(json!({ "collections": userdata::collections() }))
}

fn cors() -> CorsLayer {
    CorsLayer::new()
        // 来源放开：服务端没有账号体系，浏览器也不会带凭据（`*` 与凭据互斥）。
        .allow_origin(Any)
        // 方法显式列举：`Access-Control-Allow-Methods: *` 在部分 WebView /
        // 旧 Safari 上不被当作通配符，列举值对所有浏览器都有效。
        .allow_methods([
            Method::GET,
            Method::HEAD,
            Method::POST,
            Method::PUT,
            Method::PATCH,
            Method::DELETE,
        ])
        // 请求头按浏览器的 `Access-Control-Request-Headers` 回显：客户端可以
        // 自带 `Content-Type` / `If-None-Match` 等头，服务端不必维护白名单。
        .allow_headers(AllowHeaders::mirror_request())
        // 浏览器默认只把 CORS 安全名单内的响应头交给 JS；`ETag` 与
        // `Content-Disposition` 必须显式暴露，否则 Web 侧的资产缓存与导出文件名都拿不到。
        .expose_headers([header::ETAG, header::CONTENT_DISPOSITION])
        .max_age(PREFLIGHT_MAX_AGE)
}
