//! 应用状态：配置 + 数据库 + 插件运行时 + 下载服务 + 事件总线。

use std::sync::{Arc, OnceLock};
use std::time::Instant;

use anyhow::Result;
use breeze_core::qjs;

use crate::config::Config;
use crate::db::Db;
use crate::db::plugins;
use crate::events::EventBus;
use crate::services::download_worker::DownloadService;
use crate::services::plugin_runtime::PluginService;
use crate::services::sync_service::SyncService;

/// 全局应用状态（`axum` 的 `State`）。
#[derive(Clone)]
pub struct AppState {
    pub config: Arc<Config>,
    pub db: Arc<Db>,
    pub plugins: Arc<PluginService>,
    pub downloads: Arc<DownloadService>,
    pub sync: Arc<SyncService>,
    pub events: Arc<EventBus>,
    pub started_at: Instant,
}

impl AppState {
    /// 初始化数据目录、数据库、内置插件与 QJS 宿主。
    pub fn new(config: Config) -> Result<Self> {
        config.ensure_data_dirs()?;
        let db = Arc::new(Db::open(&config.database_path())?);
        let seeded = plugins::seed_builtins(&db)?;
        if seeded > 0 {
            tracing::info!("seeded {seeded} builtin plugin(s)");
        }

        init_qjs_host()?;

        // 持久化的运行时网络配置（代理 / DoH / TLS / 内网放行）在这里落地：
        // 必须在 init_qjs_host 之后，否则会被它的默认值覆盖。
        if let Err(error) = crate::routes::runtime::apply_persisted_network(&db) {
            tracing::warn!("failed to load persisted network config: {error:#}");
        }

        let events = Arc::new(EventBus::new());
        events.attach_db_changes(&db)?;

        let plugins = Arc::new(PluginService::new((*db).clone()));
        let downloads = Arc::new(DownloadService::new(
            (*db).clone(),
            Arc::clone(&plugins),
            Arc::clone(&events),
            config.downloads_root(),
        ));

        // 云同步服务持有服务端设备 ID 与单飞锁；构造时会把 ID 落到 app_meta。
        let sync = Arc::new(SyncService::new((*db).clone(), Arc::clone(&events))?);

        Ok(Self {
            config: Arc::new(config),
            db,
            plugins,
            downloads,
            sync,
            events,
            started_at: Instant::now(),
        })
    }

    /// 已运行秒数（健康检查用）。
    pub fn uptime_secs(&self) -> u64 {
        self.started_at.elapsed().as_secs()
    }
}

/// 进程级一次性初始化结果。
///
/// bridge 路由是进程级全局注册表，重复注册同名路由会报错，因此用一个
/// `OnceLock` 保证只执行一次（测试在同一进程里建多个 `AppState` 也安全）。
static QJS_HOST_INIT: OnceLock<Result<(), String>> = OnceLock::new();

/// 注册 QJS 宿主路由与无 GUI 环境下的默认宿主工具。
fn init_qjs_host() -> Result<()> {
    match QJS_HOST_INIT.get_or_init(register_qjs_host) {
        Ok(()) => Ok(()),
        Err(message) => Err(anyhow::anyhow!(message.clone())),
    }
}

fn register_qjs_host() -> Result<(), String> {
    // 服务端常见部署是局域网 / 容器内访问，默认放行内网地址，
    // 与 App 的 `init_app()` 行为一致。
    let mut http_config = rquickjs_playground::current_http_client_config();
    http_config.allow_private_network = true;
    rquickjs_playground::configure_http_client(http_config)
        .map_err(|error| format!("failed to configure HTTP client: {error}"))?;

    qjs::init_rust_functions().map_err(|error| format!("{error:#}"))?;
    qjs::register_headless_host_tools().map_err(|error| format!("{error:#}"))?;
    Ok(())
}
