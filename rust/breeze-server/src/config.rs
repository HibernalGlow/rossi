//! breezeweb 服务端配置：CLI 参数 / 环境变量 / 默认值。
//!
//! 优先顺序：命令行 > 环境变量 > 默认值。

use std::net::{IpAddr, SocketAddr};
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, anyhow};

/// 默认监听地址：允许局域网内的 C/S 客户端直接连。
pub const DEFAULT_HOST: &str = "0.0.0.0";
/// 默认端口。
pub const DEFAULT_PORT: u16 = 8080;
/// 默认数据目录（相对当前工作目录）。
pub const DEFAULT_DATA_DIR: &str = "./breeze_data";

/// SQLite 数据库文件名，与 Dart 侧保持一致。
pub const DATABASE_FILE_NAME: &str = "breeze.sqlite3";
/// 下载资产根目录名。
pub const DOWNLOADS_DIR_NAME: &str = "downloads";
/// 缓存根目录名（图片 / HTTP 缓存，可安全清理）。
pub const CACHE_DIR_NAME: &str = "cache";
/// 临时文件根目录名（导出中间产物等，可安全清理）。
pub const TEMP_DIR_NAME: &str = "temp";

/// 服务端运行配置。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Config {
    pub host: String,
    pub port: u16,
    pub data_dir: PathBuf,
}

/// 参数解析结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum ParsedArgs {
    Run(Config),
    Help,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            host: DEFAULT_HOST.to_string(),
            port: DEFAULT_PORT,
            data_dir: PathBuf::from(DEFAULT_DATA_DIR),
        }
    }
}

impl Config {
    pub fn new(host: impl Into<String>, port: u16, data_dir: impl Into<PathBuf>) -> Self {
        Self {
            host: host.into(),
            port,
            data_dir: data_dir.into(),
        }
    }

    /// 只读环境变量。
    pub fn from_env() -> Result<Self> {
        let mut config = Self::default();
        if let Ok(host) = std::env::var("BREEZE_HOST") {
            if !host.trim().is_empty() {
                config.host = host.trim().to_string();
            }
        }
        if let Ok(port) = std::env::var("BREEZE_PORT") {
            if !port.trim().is_empty() {
                config.port = parse_port(port.trim())?;
            }
        }
        if let Ok(dir) = std::env::var("BREEZE_DATA_DIR") {
            if !dir.trim().is_empty() {
                config.data_dir = PathBuf::from(dir.trim());
            }
        }
        Ok(config)
    }

    /// 解析命令行参数（`args` 不含程序名）。
    pub fn parse_args<I>(args: I) -> Result<ParsedArgs>
    where
        I: IntoIterator<Item = String>,
    {
        let mut config = Self::from_env()?;
        let mut iter = args.into_iter();
        while let Some(arg) = iter.next() {
            match arg.as_str() {
                "-h" | "--help" => return Ok(ParsedArgs::Help),
                "--host" => {
                    config.host = next_value(&mut iter, "--host")?;
                }
                "--port" => {
                    config.port = parse_port(&next_value(&mut iter, "--port")?)?;
                }
                "--data-dir" => {
                    config.data_dir = PathBuf::from(next_value(&mut iter, "--data-dir")?);
                }
                other if other.starts_with("--host=") => {
                    config.host = other["--host=".len()..].to_string();
                }
                other if other.starts_with("--port=") => {
                    config.port = parse_port(&other["--port=".len()..])?;
                }
                other if other.starts_with("--data-dir=") => {
                    config.data_dir = PathBuf::from(&other["--data-dir=".len()..]);
                }
                other => return Err(anyhow!("unknown argument: {other}")),
            }
        }
        if config.host.trim().is_empty() {
            return Err(anyhow!("--host must not be empty"));
        }
        Ok(ParsedArgs::Run(config))
    }

    /// 监听地址；主机名不是 IP 时报错（避免依赖 DNS 解析行为）。
    pub fn socket_addr(&self) -> Result<SocketAddr> {
        let ip: IpAddr = self
            .host
            .parse()
            .with_context(|| format!("{} is not a valid IP address", self.host))?;
        Ok(SocketAddr::new(ip, self.port))
    }

    pub fn database_path(&self) -> PathBuf {
        self.data_dir.join(DATABASE_FILE_NAME)
    }

    pub fn downloads_root(&self) -> PathBuf {
        self.data_dir.join(DOWNLOADS_DIR_NAME)
    }

    /// 缓存根目录（图片 / HTTP 缓存，`POST /api/v1/storage/clear-cache` 会清空它）。
    pub fn cache_root(&self) -> PathBuf {
        self.data_dir.join(CACHE_DIR_NAME)
    }

    /// 临时文件根目录（同样属于缓存类，可安全清空）。
    pub fn temp_root(&self) -> PathBuf {
        self.data_dir.join(TEMP_DIR_NAME)
    }

    /// 建立数据目录（数据库、下载目录与两个缓存类目录都在里面）。
    pub fn ensure_data_dirs(&self) -> Result<()> {
        create_dir(&self.data_dir)?;
        create_dir(&self.downloads_root())?;
        // 预先建好缓存目录，存储统计 / 清理不需要处理「目录不存在」的特例。
        create_dir(&self.cache_root())?;
        create_dir(&self.temp_root())?;
        Ok(())
    }
}

fn create_dir(path: &Path) -> Result<()> {
    std::fs::create_dir_all(path)
        .with_context(|| format!("failed to create data directory {}", path.display()))
}

fn next_value<I>(iter: &mut I, flag: &str) -> Result<String>
where
    I: Iterator<Item = String>,
{
    iter.next()
        .ok_or_else(|| anyhow!("{flag} requires a value"))
        .map(|value| value.trim().to_string())
}

fn parse_port(raw: &str) -> Result<u16> {
    raw.parse::<u16>()
        .with_context(|| format!("invalid port: {raw}"))
}

pub const USAGE: &str = "\
breeze-server - Breeze 单用户后端服务（无鉴权）

USAGE:
    breeze-server [OPTIONS]

OPTIONS:
    --host <HOST>         监听地址，默认 0.0.0.0      [env: BREEZE_HOST]
    --port <PORT>         监听端口，默认 8080        [env: BREEZE_PORT]
    --data-dir <PATH>     数据目录，默认 ./breeze_data [env: BREEZE_DATA_DIR]
    -h, --help            打印本帮助
";

#[cfg(test)]
mod tests {
    use super::*;

    fn args(items: &[&str]) -> Vec<String> {
        items.iter().map(|item| item.to_string()).collect()
    }

    #[test]
    fn defaults_are_applied() {
        let config = Config::default();
        assert_eq!(config.host, "0.0.0.0");
        assert_eq!(config.port, 8080);
        assert_eq!(config.data_dir, PathBuf::from("./breeze_data"));
    }

    #[test]
    fn parses_flags_and_equals_form() {
        let ParsedArgs::Run(config) = Config::parse_args(args(&[
            "--host",
            "127.0.0.1",
            "--port=9000",
            "--data-dir",
            "/tmp/b",
        ]))
        .unwrap() else {
            panic!("expected run");
        };
        assert_eq!(config.host, "127.0.0.1");
        assert_eq!(config.port, 9000);
        assert_eq!(config.data_dir, PathBuf::from("/tmp/b"));
        assert_eq!(
            config.database_path().file_name().unwrap(),
            "breeze.sqlite3"
        );
        assert_eq!(config.socket_addr().unwrap().port(), 9000);
    }

    #[test]
    fn rejects_bad_input() {
        assert!(Config::parse_args(args(&["--port", "70000"])).is_err());
        assert!(Config::parse_args(args(&["--nope"])).is_err());
        assert!(Config::parse_args(args(&["--host"])).is_err());
        let ParsedArgs::Run(config) = Config::parse_args(args(&["--host", "not-an-ip"])).unwrap()
        else {
            panic!("expected run");
        };
        assert!(config.socket_addr().is_err());
    }

    #[test]
    fn help_short_circuits() {
        assert_eq!(
            Config::parse_args(args(&["--help"])).unwrap(),
            ParsedArgs::Help
        );
    }
}
