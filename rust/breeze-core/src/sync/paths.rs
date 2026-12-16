//! 云端同步目录与文件命名规则。
//!
//! 与 Dart `ComicSyncCore` 的静态常量一一对应，保证两边看到同一份文件布局：
//!
//! - 同步根：`{appName}_{syncVersion}`（当前 `Breeze_v1`）；
//! - 旧版根：`{appName}` 与 `{appName}_setting`（读到后会迁移并删除）；
//! - 漫画数据：`comic_<timestamp>.bin` + `comic.md5`；
//! - 设置数据：`settings_<timestamp>.bin` + `settings.md5`。

/// 同步数据版本（`ComicSyncCore.syncDataVersion`）。
pub const SYNC_DATA_VERSION: &str = "v1";
/// 设置同步 schema 版本（`sync_service.dart` 的 `_settingsSyncSchemaVersion`）。
pub const SETTINGS_SYNC_SCHEMA_VERSION: &str = "v3";

/// `comic.md5`
pub const COMIC_MD5_FILE_NAME: &str = "comic.md5";
/// `settings.md5`
pub const SETTINGS_MD5_FILE_NAME: &str = "settings.md5";

/// 一份路径规则快照（app 名 + 数据版本）。
#[derive(Clone, Debug)]
pub struct SyncLayout {
    /// 应用名，默认 `Breeze`（`lib/config/global/global.dart` 的 `appName`）。
    pub app_name: String,
    /// 同步数据版本，默认 `v1`。
    pub sync_version: String,
}

impl Default for SyncLayout {
    fn default() -> Self {
        Self {
            app_name: "Breeze".to_string(),
            sync_version: SYNC_DATA_VERSION.to_string(),
        }
    }
}

impl SyncLayout {
    /// 当前同步根目录名：`Breeze_v1`。
    pub fn sync_root_name(&self) -> String {
        format!("{}_{}", self.app_name, self.sync_version)
    }

    /// 旧版数据根目录名：`Breeze`。
    pub fn legacy_data_root_name(&self) -> String {
        self.app_name.clone()
    }

    /// 旧版设置根目录名：`Breeze_setting`。
    pub fn legacy_settings_root_name(&self) -> String {
        format!("{}_setting", self.app_name)
    }

    /// 云端需要扫描的全部根目录名（顺序即优先级）。
    pub fn managed_root_names(&self) -> Vec<String> {
        vec![
            self.sync_root_name(),
            self.legacy_data_root_name(),
            self.legacy_settings_root_name(),
        ]
    }

    /// `comic_<ts>.bin`
    pub fn comic_file_name(timestamp_ms: i64) -> String {
        format!("comic_{timestamp_ms}.bin")
    }

    /// `settings_<ts>.bin`
    pub fn settings_file_name(timestamp_ms: i64) -> String {
        format!("settings_{timestamp_ms}.bin")
    }

    /// 远端路径：`{syncRoot}/comic.md5`
    pub fn comic_md5_path(&self) -> String {
        format!("{}/{}", self.sync_root_name(), COMIC_MD5_FILE_NAME)
    }

    /// 远端路径：`{syncRoot}/settings.md5`
    pub fn settings_md5_path(&self) -> String {
        format!("{}/{}", self.sync_root_name(), SETTINGS_MD5_FILE_NAME)
    }
}

/// 取出路径最后一段（兼容 `\` 分隔）。
pub fn extract_file_name(remote_path: &str) -> String {
    let normalized = remote_path.replace('\\', "/");
    normalized
        .split('/')
        .filter(|segment| !segment.is_empty())
        .next_back()
        .unwrap_or_default()
        .to_string()
}

/// 去掉前导斜杠与首尾空白。
pub fn normalize_remote_path_no_leading_slash(path: &str) -> String {
    path.replace('\\', "/")
        .trim()
        .trim_start_matches('/')
        .to_string()
}

/// `comic_<digits>.bin` 的时间戳（不是该形状时返回 `None`）。
pub fn comic_timestamp_of(file_name: &str) -> Option<i64> {
    timestamp_of(file_name, "comic_")
}

/// `settings_<digits>.bin` 的时间戳（不是该形状时返回 `None`）。
pub fn settings_timestamp_of(file_name: &str) -> Option<i64> {
    timestamp_of(file_name, "settings_")
}

fn timestamp_of(file_name: &str, prefix: &str) -> Option<i64> {
    let rest = file_name.strip_prefix(prefix)?;
    let digits = rest.strip_suffix(".bin")?;
    if digits.is_empty() || !digits.bytes().all(|byte| byte.is_ascii_digit()) {
        return None;
    }
    digits.parse::<i64>().ok()
}

pub fn is_comic_data_file_name(file_name: &str) -> bool {
    comic_timestamp_of(file_name).is_some()
}

pub fn is_settings_data_file_name(file_name: &str) -> bool {
    settings_timestamp_of(file_name).is_some()
}

/// 是否落在某个旧版根目录下（迁移时需要清理）。
pub fn is_legacy_remote_path(layout: &SyncLayout, path: &str) -> bool {
    let normalized = normalize_remote_path_no_leading_slash(path);
    let data_root = layout.legacy_data_root_name();
    let settings_root = layout.legacy_settings_root_name();
    normalized == data_root
        || normalized.starts_with(&format!("{data_root}/"))
        || normalized == settings_root
        || normalized.starts_with(&format!("{settings_root}/"))
}

/// 是否落在当前同步根目录下。
pub fn is_sync_root_path(layout: &SyncLayout, path: &str) -> bool {
    let normalized = normalize_remote_path_no_leading_slash(path);
    let root = layout.sync_root_name();
    normalized == root || normalized.starts_with(&format!("{root}/"))
}

/// 按文件名里的时间戳倒序排列（同时间戳时按路径倒序），只保留匹配的条目。
pub fn sort_files_by_timestamp_desc(paths: &[String], comic: bool) -> Vec<String> {
    let mut candidates: Vec<String> = paths
        .iter()
        .filter(|path| {
            let file_name = extract_file_name(path);
            if comic {
                is_comic_data_file_name(&file_name)
            } else {
                is_settings_data_file_name(&file_name)
            }
        })
        .cloned()
        .collect();
    candidates.sort_by(|a, b| {
        let timestamp_of = |path: &String| -> i64 {
            let file_name = extract_file_name(path);
            let parsed = if comic {
                comic_timestamp_of(&file_name)
            } else {
                settings_timestamp_of(&file_name)
            };
            parsed.unwrap_or(-1)
        };
        let a_ts = timestamp_of(a);
        let b_ts = timestamp_of(b);
        if a_ts == b_ts {
            b.cmp(a)
        } else {
            b_ts.cmp(&a_ts)
        }
    });
    candidates
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn layout_names_match_the_dart_constants() {
        let layout = SyncLayout::default();
        assert_eq!(layout.sync_root_name(), "Breeze_v1");
        assert_eq!(layout.legacy_data_root_name(), "Breeze");
        assert_eq!(layout.legacy_settings_root_name(), "Breeze_setting");
        assert_eq!(layout.comic_md5_path(), "Breeze_v1/comic.md5");
        assert_eq!(layout.settings_md5_path(), "Breeze_v1/settings.md5");
    }

    #[test]
    fn file_names_carry_the_timestamp() {
        assert_eq!(SyncLayout::comic_file_name(42), "comic_42.bin");
        assert_eq!(SyncLayout::settings_file_name(42), "settings_42.bin");
        assert_eq!(comic_timestamp_of("comic_42.bin"), Some(42));
        assert_eq!(comic_timestamp_of("comic_.bin"), None);
        assert_eq!(comic_timestamp_of("comic_4a.bin"), None);
        assert_eq!(settings_timestamp_of("settings_7.bin"), Some(7));
        assert!(!is_comic_data_file_name("settings_1.bin"));
    }

    #[test]
    fn sorts_newest_first_with_path_as_tie_breaker() {
        let paths = vec![
            "Breeze_v1/comic_1.bin".to_string(),
            "Breeze_v1/comic_3.bin".to_string(),
            "Breeze_v1/comic_2.bin".to_string(),
            "Breeze_v1/comic.md5".to_string(),
        ];
        let sorted = sort_files_by_timestamp_desc(&paths, true);
        assert_eq!(
            sorted,
            vec![
                "Breeze_v1/comic_3.bin",
                "Breeze_v1/comic_2.bin",
                "Breeze_v1/comic_1.bin",
            ]
        );
    }

    #[test]
    fn classifies_root_and_legacy_paths() {
        let layout = SyncLayout::default();
        assert!(is_sync_root_path(&layout, "/Breeze_v1/comic.md5"));
        assert!(!is_sync_root_path(&layout, "/Breeze/comic.md5"));
        assert!(is_legacy_remote_path(&layout, "Breeze/x.bin"));
        assert!(is_legacy_remote_path(&layout, "Breeze_setting/y.bin"));
        assert!(!is_legacy_remote_path(&layout, "Breeze_v1/y.bin"));
        assert_eq!(extract_file_name("/a/b/c.bin"), "c.bin");
    }
}
