//! `breeze-server` 二进制入口。
//!
//! 注：因精力问题，服务端与 Web / C/S 模式目前暂停推进，现有代码暂作保留。

use anyhow::Result;
use breeze_server::config::{Config, ParsedArgs, USAGE};
use breeze_server::{AppState, app};
use std::sync::Arc;
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() -> Result<()> {
    init_tracing();

    let ParsedArgs::Run(config) = Config::parse_args(std::env::args().skip(1))? else {
        print!("{USAGE}");
        return Ok(());
    };

    tracing::info!(
        "starting breeze-server data_dir={} host={} port={}",
        config.data_dir.display(),
        config.host,
        config.port
    );

    let address = config.socket_addr()?;
    let state = AppState::new(config)?;
    // 后台自动同步：读 `UserSetting` 里的 syncSetting 排期，设置变更时重新排期。
    let (shutdown_tx, shutdown_rx) = tokio::sync::watch::channel(false);
    let sync_service = Arc::clone(&state.sync);
    let scheduler = tokio::spawn(async move {
        sync_service.scheduler_loop(shutdown_rx).await;
    });
    let router = app(state);

    let listener = tokio::net::TcpListener::bind(address).await?;
    tracing::info!("listening on http://{address}");

    axum::serve(listener, router)
        .with_graceful_shutdown(shutdown_signal())
        .await?;
    let _ = shutdown_tx.send(true);
    scheduler.abort();
    Ok(())
}

fn init_tracing() {
    let filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new("info,breeze_server=info,breeze_core=info"));
    let _ = tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_target(true)
        .try_init();
}

async fn shutdown_signal() {
    let _ = tokio::signal::ctrl_c().await;
    tracing::info!("shutdown signal received");
}
