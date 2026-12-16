//! 云同步与数据备份的原子操作：整库导出、清库 + 全量恢复、同步覆盖。
//!
//! 这些操作跨十几张表，必须整体成功或整体回滚，所以全部写在单个 SQLite
//! 事务里；闭包内只调用 `conn_*` 系列（连接级）辅助函数，避免在已持锁的
//! 连接上重入句柄层。

use anyhow::{Context, Result};
use rusqlite::Connection;
use serde_json::{Map, Value};

use crate::db::repos::{self, bookmarks, download_tasks, downloads, favorites, folders, follows};
use crate::db::repos::{
    histories, legacy, links, plugins, reader, search_subscriptions, user_settings,
};
use crate::db::row::EntitySpec;
use crate::db::sql;

/// `ComicFolderType.download.name`。
const TYPE_DOWNLOAD: &str = "download";

// ---------------------------------------------------------------------------
// 同步覆盖
// ---------------------------------------------------------------------------

/// 原子替换云同步覆盖的全部漫画域数据。
///
/// `payload` 是 `{favorites, histories, follows, searchSubscriptions,
/// readPreferences, readChapters, folders, links}` 的 JSON 对象，每项是模型
/// `toJson()` 的数组；旧客户端上传的负载缺少某一项时按空数组处理。
pub fn replace_synced_comic_data(handle: i64, payload: &Value) -> Result<()> {
    let object = payload
        .as_object()
        .context("synced comic data must be a JSON object")?;
    let rows = |key: &str| -> Vec<Value> {
        object
            .get(key)
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default()
    };
    let favorites_rows = rows("favorites");
    let histories_rows = rows("histories");
    let follows_rows = rows("follows");
    let subscription_rows = rows("searchSubscriptions");
    let preference_rows = rows("readPreferences");
    let chapter_rows = rows("readChapters");
    let chapter_mark_rows = rows("chapterReadMarks");
    let folder_rows = rows("folders");
    let link_rows = rows("links");

    sql::in_transaction(handle, |conn| {
        for table in [
            favorites::SPEC.table,
            histories::SPEC.table,
            follows::SPEC.table,
            search_subscriptions::SPEC.table,
            folders::SPEC.table,
            links::SPEC.table,
            reader::PREFERENCE_SPEC.table,
            reader::CHAPTER_SPEC.table,
            reader::CHAPTER_MARK_SPEC.table,
        ] {
            repos::conn_delete(conn, table, None, &[])?;
        }
        repos::conn_put_many(conn, &favorites::SPEC, &favorites_rows)?;
        repos::conn_put_many(conn, &histories::SPEC, &histories_rows)?;
        repos::conn_put_many(conn, &follows::SPEC, &follows_rows)?;
        repos::conn_put_many(conn, &search_subscriptions::SPEC, &subscription_rows)?;
        repos::conn_put_many(conn, &reader::PREFERENCE_SPEC, &preference_rows)?;
        repos::conn_put_many(conn, &reader::CHAPTER_SPEC, &chapter_rows)?;
        repos::conn_put_many(conn, &reader::CHAPTER_MARK_SPEC, &chapter_mark_rows)?;
        repos::conn_put_many(conn, &folders::SPEC, &folder_rows)?;
        repos::conn_put_many(conn, &links::SPEC, &link_rows)?;
        Ok(())
    })
}

// ---------------------------------------------------------------------------
// 全库导出
// ---------------------------------------------------------------------------

/// 数据备份/启动快照使用的全库 JSON（键名与旧 ObjectBox 备份保持兼容）。
///
/// `include_download_folders` 为 false 时不导出下载书架的文件夹和链接，
/// 用于「不包含已下载漫画」的备份；本机下载目录结构仍由导入方保留。
pub fn collect_all_data_json(
    handle: i64,
    remove_ids: bool,
    include_download_folders: bool,
    user_setting_json: Option<&str>,
) -> Result<String> {
    sql::in_read_snapshot(handle, |conn| {
        let mut comic_folders = collect(conn, &folders::SPEC)?;
        let mut comic_links = collect(conn, &links::SPEC)?;
        if !include_download_folders {
            drop_download_type(&mut comic_folders);
            drop_download_type(&mut comic_links);
        }
        // UserSetting 的模型形态（`globalSetting` 等对象）只有 Dart 侧能给出
        // 默认值，所以由调用方传 `toJson()` 文本来；没传时退回库里那一行。
        let user_settings = match user_setting_json {
            Some(text) => vec![repos::parse_value(text)?],
            None => user_settings::conn_get(conn)?.into_iter().collect(),
        };
        let plugin_infos = repos::conn_models(
            conn,
            &plugins::INFO_SPEC,
            "SELECT i.*, COALESCE(s.\"originScript\", '') AS \"originScript\", \
             COALESCE(s.\"scriptUpdatedAt\", 0) AS \"scriptUpdatedAt\" \
             FROM \"PluginInfo\" i LEFT JOIN \"PluginScript\" s ON s.\"uuid\"=i.\"uuid\" \
             ORDER BY i.\"id\"",
            &[],
        )?;

        let mut data = Map::new();
        let mut push = |key: &str, records: Vec<Value>| {
            data.insert(
                key.to_string(),
                Value::Array(strip_ids(records, remove_ids)),
            );
        };
        push("bikaComicHistory", collect(conn, &legacy::BIKA_HISTORY)?);
        push("bikaComicDownload", collect(conn, &legacy::BIKA_DOWNLOAD)?);
        push("jmFavorite", collect(conn, &legacy::JM_FAVORITE)?);
        push("jmHistory", collect(conn, &legacy::JM_HISTORY)?);
        push("jmDownload", collect(conn, &legacy::JM_DOWNLOAD)?);
        push("unifiedComicFavorite", collect(conn, &favorites::SPEC)?);
        push("unifiedComicHistory", collect(conn, &histories::SPEC)?);
        push("comicFollow", collect(conn, &follows::SPEC)?);
        push("unifiedComicDownload", collect(conn, &downloads::SPEC)?);
        push("userSetting", user_settings);
        push("downloadTask", collect(conn, &download_tasks::SPEC)?);
        push("pluginConfig", collect(conn, &plugins::CONFIG_SPEC)?);
        push("pluginInfo", plugin_infos);
        push("comicFolder", comic_folders);
        push("comicLink", comic_links);
        push(
            "comicReadPreference",
            collect(conn, &reader::PREFERENCE_SPEC)?,
        );
        push("comicReadChapter", collect(conn, &reader::CHAPTER_SPEC)?);
        push(
            "comicChapterReadMark",
            collect(conn, &reader::CHAPTER_MARK_SPEC)?,
        );
        push("searchBookmark", collect(conn, &bookmarks::SPEC)?);
        push(
            "searchSubscription",
            collect(conn, &search_subscriptions::SPEC)?,
        );
        Ok(Value::Object(data).to_string())
    })
}

fn collect(conn: &Connection, spec: &EntitySpec) -> Result<Vec<Value>> {
    let statement = format!(
        "SELECT * FROM {} ORDER BY {}",
        repos::quote(spec.table),
        repos::quote("id")
    );
    repos::conn_models(conn, spec, &statement, &[])
}

fn drop_download_type(records: &mut Vec<Value>) {
    records.retain(|record| {
        record
            .get("typeData")
            .and_then(Value::as_str)
            .unwrap_or_default()
            != TYPE_DOWNLOAD
    });
}

fn strip_ids(records: Vec<Value>, remove_ids: bool) -> Vec<Value> {
    if !remove_ids {
        return records;
    }
    records
        .into_iter()
        .map(|record| match record {
            Value::Object(mut map) => {
                map.remove("id");
                Value::Object(map)
            }
            other => other,
        })
        .collect()
}

// ---------------------------------------------------------------------------
// 备份恢复
// ---------------------------------------------------------------------------

/// 原子导入备份数据：清库 + 恢复全部表，失败回滚保留导入前数据。
///
/// `data_json` 为备份内 `objectbox.json` 的内容（`None` 时只清空数据）；
/// `include_downloads` 为 false 时保留本机下载记录与下载书架目录；
/// `device_id` 用于恢复文件夹/链接时递增版本向量计数。
///
/// 返回备份里的 `globalSettingData`（供调用方推回 `GlobalSettingCubit`），
/// 备份没有全局设置时返回 `None`。
pub fn restore_backup_data(
    handle: i64,
    data_json: Option<&str>,
    include_downloads: bool,
    device_id: &str,
) -> Result<Option<String>> {
    let json = match data_json {
        Some(text) => Some(repos::parse_value(text)?),
        None => None,
    };
    let preserve_downloads = !include_downloads;
    sql::in_transaction(handle, |conn| {
        clear_all_data(conn, preserve_downloads)?;
        match &json {
            Some(json) => restore_all_data(conn, json, preserve_downloads, device_id),
            None => Ok(None),
        }
    })
}

/// 清空所有业务表。
///
/// `preserve_downloads` 为 true 时保留下载记录，用于导入不含下载文件的备份，
/// 避免本机已下载文件变成无记录的孤儿文件。下载任务在任何情况下都不会被
/// 导入，因此下载任务表总是被清空。
fn clear_all_data(conn: &Connection, preserve_downloads: bool) -> Result<()> {
    let download_tables = [legacy::BIKA_DOWNLOAD.table, legacy::JM_DOWNLOAD.table];
    for table in [
        legacy::BIKA_HISTORY.table,
        legacy::BIKA_DOWNLOAD.table,
        legacy::JM_FAVORITE.table,
        legacy::JM_HISTORY.table,
        legacy::JM_DOWNLOAD.table,
    ] {
        if preserve_downloads && download_tables.contains(&table) {
            continue;
        }
        repos::conn_delete(conn, table, None, &[])?;
    }
    repos::conn_delete(conn, favorites::SPEC.table, None, &[])?;
    repos::conn_delete(conn, histories::SPEC.table, None, &[])?;
    repos::conn_delete(conn, follows::SPEC.table, None, &[])?;
    if !preserve_downloads {
        repos::conn_delete(conn, downloads::SPEC.table, None, &[])?;
    }
    // UserSetting 不在这里清：应用其他位置假设它的 id 始终为 1，
    // 恢复时直接覆盖该槽位（见 `restore_user_setting`）。
    repos::conn_delete(conn, download_tasks::SPEC.table, None, &[])?;
    repos::conn_delete(conn, plugins::CONFIG_SPEC.table, None, &[])?;
    plugins::conn_remove_all_infos(conn)?;
    if preserve_downloads {
        // 不含下载文件的备份不包含下载书架；只清空会从备份恢复的收藏/历史
        // 目录，保留本机下载文件夹和链接，避免下载记录还在但目录结构丢失。
        for table in [folders::SPEC.table, links::SPEC.table] {
            for type_data in ["favorite", "history"] {
                repos::conn_delete(
                    conn,
                    table,
                    Some("\"typeData\"=?"),
                    &[Value::from(type_data)],
                )?;
            }
        }
    } else {
        repos::conn_delete(conn, folders::SPEC.table, None, &[])?;
        repos::conn_delete(conn, links::SPEC.table, None, &[])?;
    }
    repos::conn_delete(conn, reader::PREFERENCE_SPEC.table, None, &[])?;
    repos::conn_delete(conn, reader::CHAPTER_SPEC.table, None, &[])?;
    repos::conn_delete(conn, reader::CHAPTER_MARK_SPEC.table, None, &[])?;
    repos::conn_delete(conn, bookmarks::SPEC.table, None, &[])?;
    repos::conn_delete(conn, search_subscriptions::SPEC.table, None, &[])?;
    Ok(())
}

fn restore_all_data(
    conn: &Connection,
    json: &Value,
    preserve_downloads: bool,
    device_id: &str,
) -> Result<Option<String>> {
    // 为缺少 `id` 的 JSON 补默认 0，避免模型 `fromJson` 对 `id` 做非空转换时崩溃。
    let rows_of = |key: &str| -> Vec<Value> {
        json.get(key)
            .and_then(Value::as_array)
            .map(|items| {
                items
                    .iter()
                    .filter(|item| item.is_object())
                    .map(with_default_id)
                    .collect()
            })
            .unwrap_or_default()
    };

    legacy::conn_restore_rows(conn, &legacy::BIKA_HISTORY, &rows_of("bikaComicHistory"))?;
    if !preserve_downloads {
        legacy::conn_restore_rows(conn, &legacy::BIKA_DOWNLOAD, &rows_of("bikaComicDownload"))?;
    }
    legacy::conn_restore_rows(conn, &legacy::JM_FAVORITE, &rows_of("jmFavorite"))?;
    legacy::conn_restore_rows(conn, &legacy::JM_HISTORY, &rows_of("jmHistory"))?;
    if !preserve_downloads {
        legacy::conn_restore_rows(conn, &legacy::JM_DOWNLOAD, &rows_of("jmDownload"))?;
    }

    repos::conn_put_many(conn, &favorites::SPEC, &rows_of("unifiedComicFavorite"))?;
    repos::conn_put_many(conn, &histories::SPEC, &rows_of("unifiedComicHistory"))?;
    repos::conn_put_many(conn, &follows::SPEC, &rows_of("comicFollow"))?;
    // 不含下载文件的备份：本机下载记录保留，备份里的下载行不再写入，
    // 否则 uniqueKey 冲突（备份 JSON 始终包含下载表）。
    if !preserve_downloads {
        repos::conn_put_many(conn, &downloads::SPEC, &rows_of("unifiedComicDownload"))?;
    }
    let restored_global = restore_user_setting(conn, json.get("userSetting"))?;
    // 下载任务不导入，避免恢复后继续执行已过期的下载任务。
    plugins::conn_put_configs(conn, &rows_of("pluginConfig"))?;
    plugins::conn_put_infos_with_scripts(conn, &rows_of("pluginInfo"))?;
    repos::conn_put_many(
        conn,
        &folders::SPEC,
        &restore_typed_rows(&rows_of("comicFolder"), preserve_downloads, device_id),
    )?;
    repos::conn_put_many(
        conn,
        &links::SPEC,
        &restore_typed_rows(&rows_of("comicLink"), preserve_downloads, device_id),
    )?;
    repos::conn_put_many(
        conn,
        &reader::PREFERENCE_SPEC,
        &rows_of("comicReadPreference"),
    )?;
    // 章节与书签历史上是逐条 put，这里保持同一语义。
    for record in rows_of("comicReadChapter") {
        repos::conn_put(conn, &reader::CHAPTER_SPEC, &record)?;
    }
    repos::conn_put_many(
        conn,
        &reader::CHAPTER_MARK_SPEC,
        &rows_of("comicChapterReadMark"),
    )?;
    for record in rows_of("searchBookmark") {
        repos::conn_put(conn, &bookmarks::SPEC, &record)?;
    }
    // 旧备份没有这一段（`rows_of` 返回空数组），恢复后订阅表为空。
    repos::conn_put_many(
        conn,
        &search_subscriptions::SPEC,
        &rows_of("searchSubscription"),
    )?;
    Ok(restored_global)
}

/// 文件夹/链接：按需跳过下载目录，并给版本向量做一次本机 bump。
fn restore_typed_rows(records: &[Value], preserve_downloads: bool, device_id: &str) -> Vec<Value> {
    records
        .iter()
        .filter(|record| {
            !preserve_downloads
                || record
                    .get("typeData")
                    .and_then(Value::as_str)
                    .unwrap_or_default()
                    != TYPE_DOWNLOAD
        })
        .map(|record| {
            let mut record = record.clone();
            if let Value::Object(map) = &mut record {
                let vector = repos::bump_version_vector(map.get("versionVectorJson"), device_id);
                map.insert("versionVectorJson".to_string(), Value::from(vector));
            }
            record
        })
        .collect()
}

/// 恢复 `UserSetting`：覆盖 id=1 槽位，备份没有的字段沿用本机值。
///
/// 返回备份里的 `globalSettingData`（非空时），由调用方推回 UI isolate。
fn restore_user_setting(conn: &Connection, list: Option<&Value>) -> Result<Option<String>> {
    let Some(first) = list
        .and_then(Value::as_array)
        .and_then(|items| items.first())
        .and_then(Value::as_object)
    else {
        return Ok(None);
    };
    let backup = with_default_id(&Value::Object(first.clone()));
    let backup_text = |key: &str| -> Option<String> {
        backup.get(key).and_then(Value::as_str).map(str::to_owned)
    };
    let current = repos::conn_rows(
        conn,
        "SELECT * FROM \"UserSetting\" WHERE \"id\"=1 LIMIT 1",
        &[],
    )?
    .into_iter()
    .next()
    .unwrap_or_default();

    let backup_global = backup_text("globalSettingData");
    let has_backup_global = backup_global
        .as_deref()
        .is_some_and(|value| !value.is_empty());
    let non_empty = |value: Option<String>| value.filter(|text| !text.is_empty());

    let global = if has_backup_global {
        backup_global.clone()
    } else {
        repos::column_text_opt(&current, "globalSettingData")
    };
    let bika = non_empty(backup_text("bikaSettingData"))
        .or_else(|| repos::column_text_opt(&current, "bikaSettingData"));
    let jm = non_empty(backup_text("jmSettingData"))
        .or_else(|| repos::column_text_opt(&current, "jmSettingData"));
    let jm_jwt = backup_text("jmJwt")
        .or_else(|| repos::column_text_opt(&current, "jmJwt"))
        .unwrap_or_default();

    repos::conn_execute(
        conn,
        "INSERT INTO \"UserSetting\" \
         (\"id\",\"globalSettingData\",\"bikaSettingData\",\"jmSettingData\",\"jmJwt\") \
         VALUES (1,?,?,?,?) ON CONFLICT(\"id\") DO UPDATE SET \
         \"globalSettingData\"=excluded.\"globalSettingData\",\
         \"bikaSettingData\"=excluded.\"bikaSettingData\",\
         \"jmSettingData\"=excluded.\"jmSettingData\",\"jmJwt\"=excluded.\"jmJwt\"",
        &[
            optional_text(global),
            optional_text(bika),
            optional_text(jm),
            Value::from(jm_jwt),
        ],
    )?;
    Ok(if has_backup_global {
        backup_global
    } else {
        None
    })
}

fn optional_text(value: Option<String>) -> Value {
    match value {
        Some(text) => Value::from(text),
        None => Value::Null,
    }
}

fn with_default_id(record: &Value) -> Value {
    let mut record = record.clone();
    if let Value::Object(map) = &mut record
        && !map.get("id").is_some_and(|value| !value.is_null())
    {
        map.insert("id".to_string(), Value::from(0));
    }
    record
}
