use rossi_cli::RossiCliModule;
use venire_cli_core::{CliHost, MountMode};

fn build_host() -> CliHost {
    let mut host = CliHost::new(
        "rossi",
        "Rossi 独立跨平台漫画阅读与本地库 CLI（复用 rossi_cli 模块）",
        env!("CARGO_PKG_VERSION"),
    );
    host.mount_module(Box::new(RossiCliModule), MountMode::RootPromoted);
    host
}

#[tokio::main]
async fn main() {
    let code = build_host().run_with_args(std::env::args_os()).await;
    std::process::exit(code);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn rossi_standalone_promotes_module_commands_to_root() {
        let catalog = build_host().export_schema_catalog();
        let search_cmd = catalog["commands"]
            .as_array()
            .unwrap()
            .iter()
            .find(|c| c["id"] == "rossi.search")
            .expect("rossi.search must be mounted");
        assert_eq!(search_cmd["cli_path"], serde_json::json!(["search"]));

        let code = build_host()
            .run_with_args(["rossi", "--format", "json", "search", "manga"])
            .await;
        assert_eq!(code, 0);
    }
}
