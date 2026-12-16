//! SQLite API：通用执行层 + 各领域仓库。
//!
//! 建表/迁移、全部业务 SQL 与行形状转换都在 `breeze_core::db`：Dart 只传模型
//! `toJson()` 文本，拿回模型 `fromJson()` 需要的 JSON，不再书写任何 SQL。
//! 通用 `db_query` / `db_execute` / 事务接口保留给白盒测试与数据库层内部。

use anyhow::{Context, Result};
use flutter_rust_bridge::frb;
use serde_json::{Map, Value, json};

use crate::db::obx_archive::archive_objectbox_data;
use crate::db::obx_reader::read_objectbox_database;
use crate::db::plugin_config;
use crate::db::repos;
use crate::db::schema;
use crate::db::sql;
use crate::frb_generated::StreamSink;

/// 在 tokio 的 blocking 线程池执行 SQLite / LMDB 同步调用。
///
/// FRB 的 `async fn` 直接跑在共享 tokio runtime 上；rusqlite 的查询、
/// `BEGIN IMMEDIATE` 等锁、COMMIT fsync 和 WAL checkpoint 都是阻塞操作，
/// 留在 async worker 上会拖住同一 runtime 的 HTTP / QJS 任务。
async fn run_db<F, T>(f: F) -> Result<T>
where
    F: FnOnce() -> Result<T> + Send + 'static,
    T: Send + 'static,
{
    tokio::task::spawn_blocking(f)
        .await
        .context("database blocking task failed")?
}

#[frb]
pub async fn db_open(path: String) -> Result<i64> {
    run_db(move || sql::open(&path)).await
}

#[frb]
pub async fn db_close(handle: i64) -> Result<()> {
    run_db(move || sql::close(handle)).await
}

/// 合并写入插件配置，返回与旧 Dart 实现一致的 `{"ok":true}`。
#[frb]
pub async fn db_plugin_config_save(
    handle: i64,
    name: String,
    key: String,
    value: String,
) -> Result<String> {
    run_db(move || {
        plugin_config::save_value(handle, &name, &key, &value)?;
        Ok(plugin_config::save_response_string())
    })
    .await
}

/// 读取插件配置，返回 `{"ok":true,"value":...}`（value 为 JSON 文本内嵌）。
#[frb]
pub async fn db_plugin_config_load(
    handle: i64,
    name: String,
    key: String,
    fallback: String,
) -> Result<String> {
    run_db(move || {
        let value = plugin_config::load_value(handle, &name, &key, &fallback)?;
        Ok(plugin_config::load_response_string(value))
    })
    .await
}

/// 查询返回 JSON 数组：`[{"col": value, ...}, ...]`。
#[frb]
pub async fn db_query(handle: i64, sql_text: String, params_json: String) -> Result<String> {
    run_db(move || sql::get(handle)?.query_json(&sql_text, &params_json)).await
}

/// 执行单条语句，返回 `{"changes": n, "lastInsertId": id}`。
#[frb]
pub async fn db_execute(handle: i64, sql_text: String, params_json: String) -> Result<String> {
    run_db(move || sql::get(handle)?.execute(&sql_text, &params_json)).await
}

/// 执行多条语句（建表/索引/迁移脚本）。
#[frb]
pub async fn db_execute_script(handle: i64, sql_text: String) -> Result<()> {
    run_db(move || sql::get(handle)?.execute_script(&sql_text)).await
}

/// 事务使用独立连接；`write=false` 时是只读事务。
#[frb]
pub async fn db_begin(handle: i64, write: bool) -> Result<i64> {
    run_db(move || sql::begin(handle, write)).await
}

#[frb]
pub async fn db_commit(tx: i64) -> Result<()> {
    run_db(move || sql::commit(tx)).await
}

#[frb]
pub async fn db_rollback(tx: i64) -> Result<()> {
    run_db(move || sql::rollback(tx)).await
}

/// 订阅表变更。事务提交/主连接 autocommit 后推送一次去重表名列表。
#[frb]
pub fn db_watch_changes(handle: i64, sink: StreamSink<Vec<String>>) -> Result<()> {
    let db = sql::get(handle)?;
    db.bus.add_listener(Box::new(move |tables| {
        let _ = sink.add(tables);
    }));
    Ok(())
}

/// 只读取旧 ObjectBox LMDB，不写 SQLite。
///
/// 返回格式：
/// `{"objectRows":55,"skippedRows":0,"entities":{"UserSetting":[{...}]}}`
/// 日期为 Unix 毫秒整数，List<String> 为 JSON 数组。
#[frb]
pub async fn db_inspect_objectbox(old_dir: String) -> Result<String> {
    run_db(move || {
        let snapshot = read_objectbox_database(std::path::Path::new(&old_dir))?;
        let mut entities = Map::new();
        for (name, records) in snapshot.records {
            entities.insert(
                name,
                Value::Array(records.into_iter().map(Value::Object).collect()),
            );
        }
        Ok(json!({
            "objectRows": snapshot.object_rows,
            "skippedRows": snapshot.skipped_rows,
            "entities": entities,
        })
        .to_string())
    })
    .await
}

/// 压缩迁移完成后的旧 ObjectBox `data.mdb`。
///
/// 归档写到同目录的 `data.mdb.7z`；只有完整解压并核对 MD5 与原文件一致后
/// 才会删除 `data.mdb`。失败时保留原文件，调用方可在下次启动重试。
#[frb]
pub async fn db_archive_objectbox_data(old_dir: String) -> Result<String> {
    run_db(move || {
        let outcome = archive_objectbox_data(std::path::Path::new(&old_dir))?;
        Ok(json!({
            "status": outcome.status.as_str(),
            "oldDir": old_dir,
            "originalBytes": outcome.original_bytes,
            "archiveBytes": outcome.archive_bytes,
        })
        .to_string())
    })
    .await
}

// ---------------------------------------------------------------------------
// schema / 旧数据导入
// ---------------------------------------------------------------------------

/// 建表 + 迁移到当前 schema 版本（唯一实现，Dart 侧不再重复 SQL）。
#[frb]
pub async fn db_ensure_schema(handle: i64) -> Result<()> {
    run_db(move || schema::ensure_schema(handle)).await
}

/// 当前 `PRAGMA user_version`，供 Dart 判定「库比应用新」。
#[frb]
pub async fn db_schema_version(handle: i64) -> Result<i64> {
    run_db(move || schema::read_user_version(handle)).await
}

/// 一次性把旧 ObjectBox LMDB 导入 SQLite，返回 `{"state": "done|none|imported"}`。
#[frb]
pub async fn db_import_objectbox(handle: i64, old_dir: String) -> Result<String> {
    run_db(move || repos::objectbox::import(handle, &old_dir)).await
}

// ---------------------------------------------------------------------------
// 收藏
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_favorites_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::favorites::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_favorites_get_by_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::favorites::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_favorites_get_by_keys(handle: i64, unique_keys: Vec<String>) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::favorites::get_by_keys(
            handle,
            &unique_keys,
        )?))
    })
    .await
}

#[frb]
pub async fn db_favorites_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::favorites::get_all(handle)?))).await
}

#[frb]
pub async fn db_favorites_list_keys_by_source(handle: i64, source: String) -> Result<Vec<String>> {
    run_db(move || repos::favorites::list_keys_by_source(handle, &source)).await
}

#[frb]
pub async fn db_favorites_list_active(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::favorites::list_active(handle)?))).await
}

#[frb]
pub async fn db_favorites_list_active_keys(handle: i64) -> Result<Vec<String>> {
    run_db(move || repos::favorites::list_active_keys(handle)).await
}

#[frb]
pub async fn db_favorites_count(handle: i64) -> Result<i64> {
    run_db(move || repos::favorites::count(handle)).await
}

#[frb]
pub async fn db_favorites_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::favorites::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_favorites_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::favorites::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_favorites_mark_deleted_by_keys(
    handle: i64,
    unique_keys: Vec<String>,
) -> Result<i64> {
    run_db(move || repos::favorites::mark_deleted_by_keys(handle, &unique_keys)).await
}

#[frb]
pub async fn db_favorites_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::favorites::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_favorites_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::favorites::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 历史
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_histories_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::histories::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_histories_get_by_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::histories::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_histories_get_by_keys(handle: i64, unique_keys: Vec<String>) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::histories::get_by_keys(
            handle,
            &unique_keys,
        )?))
    })
    .await
}

#[frb]
pub async fn db_histories_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::histories::get_all(handle)?))).await
}

#[frb]
pub async fn db_histories_list_keys_by_source(handle: i64, source: String) -> Result<Vec<String>> {
    run_db(move || repos::histories::list_keys_by_source(handle, &source)).await
}

#[frb]
pub async fn db_histories_list_active(
    handle: i64,
    ascending: bool,
    limit: Option<i64>,
    offset: Option<i64>,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::histories::list_active(
            handle, ascending, limit, offset,
        )?))
    })
    .await
}

#[frb]
pub async fn db_histories_count(handle: i64) -> Result<i64> {
    run_db(move || repos::histories::count(handle)).await
}

#[frb]
pub async fn db_histories_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::histories::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_histories_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::histories::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_histories_mark_deleted_by_keys(
    handle: i64,
    unique_keys: Vec<String>,
) -> Result<i64> {
    run_db(move || repos::histories::mark_deleted_by_keys(handle, &unique_keys)).await
}

#[frb]
pub async fn db_histories_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::histories::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_histories_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::histories::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 下载记录
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_downloads_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::downloads::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_downloads_get_by_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::downloads::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_downloads_get_by_keys(handle: i64, unique_keys: Vec<String>) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::downloads::get_by_keys(
            handle,
            &unique_keys,
        )?))
    })
    .await
}

#[frb]
pub async fn db_downloads_get_chapters_json(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || repos::downloads::get_chapters_json(handle, &unique_key)).await
}

#[frb]
pub async fn db_downloads_get_detail_json(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || repos::downloads::get_detail_json(handle, &unique_key)).await
}

#[frb]
pub async fn db_downloads_get_chapter_payload(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || repos::downloads::get_chapter_payload(handle, &unique_key)).await
}

#[frb]
pub async fn db_downloads_get_shelf_by_keys(
    handle: i64,
    unique_keys: Vec<String>,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::downloads::get_shelf_by_keys(
            handle,
            &unique_keys,
        )?))
    })
    .await
}

#[frb]
pub async fn db_downloads_get_first_by_comic_id(
    handle: i64,
    comic_id: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::downloads::get_first_by_comic_id(
            handle, &comic_id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_downloads_get_active_storage_root(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || repos::downloads::get_active_storage_root(handle, &unique_key)).await
}

#[frb]
pub async fn db_downloads_list_active_sources(handle: i64) -> Result<Vec<String>> {
    run_db(move || repos::downloads::list_active_sources(handle)).await
}

#[frb]
pub async fn db_downloads_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::downloads::get_all(handle)?))).await
}

#[frb]
pub async fn db_downloads_list_keys_by_source(handle: i64, source: String) -> Result<Vec<String>> {
    run_db(move || repos::downloads::list_keys_by_source(handle, &source)).await
}

#[frb]
pub async fn db_downloads_list_active(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::downloads::list_active(handle)?))).await
}

#[frb]
pub async fn db_downloads_count(handle: i64) -> Result<i64> {
    run_db(move || repos::downloads::count(handle)).await
}

#[frb]
pub async fn db_downloads_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::downloads::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_downloads_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::downloads::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_downloads_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::downloads::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_downloads_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::downloads::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 文件夹
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_folders_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::folders::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_folders_get_by_unique_key(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::folders::get_by_unique_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_get_by_sync_id(handle: i64, sync_id: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::folders::get_by_sync_id(
            handle, &sync_id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::folders::get_all(handle)?))).await
}

#[frb]
pub async fn db_folders_list_by_type(
    handle: i64,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::folders::list_by_type(
            handle, &type_data, ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_list_children(
    handle: i64,
    parent_sync_id: Option<String>,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::folders::list_children(
            handle,
            parent_sync_id.as_deref(),
            &type_data,
            ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_list_active_by_type(
    handle: i64,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::folders::list_active_by_type(
            handle, &type_data, ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_list_active_children(
    handle: i64,
    parent_sync_id: Option<String>,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::folders::list_active_children(
            handle,
            parent_sync_id.as_deref(),
            &type_data,
            ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_list_by_sync_ids(handle: i64, sync_ids: Vec<String>) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::folders::list_by_sync_ids(
            handle, &sync_ids,
        )?))
    })
    .await
}

#[frb]
pub async fn db_folders_count(handle: i64) -> Result<i64> {
    run_db(move || repos::folders::count(handle)).await
}

#[frb]
pub async fn db_folders_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::folders::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_folders_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::folders::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_folders_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::folders::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_folders_remove_by_type(handle: i64, type_data: String) -> Result<i64> {
    run_db(move || Ok(repos::folders::remove_by_type(handle, &type_data)? as i64)).await
}

#[frb]
pub async fn db_folders_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::folders::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 链接
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_links_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::links::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_links_get_by_unique_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::links::get_by_unique_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::links::get_all(handle)?))).await
}

#[frb]
pub async fn db_links_list_by_type(
    handle: i64,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_by_type(
            handle, &type_data, ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_list_by_folder(
    handle: i64,
    folder_sync_id: Option<String>,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_by_folder(
            handle,
            folder_sync_id.as_deref(),
            &type_data,
            ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_list_active_by_type(
    handle: i64,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_active_by_type(
            handle, &type_data, ascending,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_list_active_by_folder(
    handle: i64,
    folder_sync_id: Option<String>,
    type_data: String,
    ascending: bool,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_active_by_folder(
            handle,
            folder_sync_id.as_deref(),
            &type_data,
            ascending,
        )?))
    })
    .await
}

/// 书架分页查询（`sort` 取 `dd`/`da`/`vd`/`va`）。
#[frb]
pub async fn db_links_list_shelf_links(
    handle: i64,
    type_data: String,
    folder_sync_id: Option<String>,
    all_folders: bool,
    sort: String,
    offset: i64,
    limit: i64,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_shelf_links(
            handle,
            &type_data,
            folder_sync_id.as_deref(),
            all_folders,
            &sort,
            offset,
            limit,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_count_active_by_folder(
    handle: i64,
    type_data: String,
    sources: Vec<String>,
) -> Result<String> {
    run_db(move || {
        let counts = repos::links::count_active_by_folder(handle, &type_data, &sources)?;
        Ok(repos::object_json(counts))
    })
    .await
}

#[frb]
pub async fn db_links_latest_comic_key_by_folder(
    handle: i64,
    type_data: String,
    sources: Vec<String>,
) -> Result<String> {
    run_db(move || {
        let latest = repos::links::latest_comic_key_by_folder(handle, &type_data, &sources)?;
        Ok(repos::object_json(latest))
    })
    .await
}

#[frb]
pub async fn db_links_list_active_by_comic(
    handle: i64,
    comic_unique_key: String,
    type_data: String,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_active_by_comic(
            handle,
            &comic_unique_key,
            &type_data,
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_list_by_comic(
    handle: i64,
    comic_unique_key: String,
    type_data: Option<String>,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_by_comic(
            handle,
            &comic_unique_key,
            type_data.as_deref(),
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_list_by_folder_sync_ids(
    handle: i64,
    sync_ids: Vec<String>,
    type_data: Option<String>,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::links::list_by_folder_sync_ids(
            handle,
            &sync_ids,
            type_data.as_deref(),
        )?))
    })
    .await
}

#[frb]
pub async fn db_links_count(handle: i64) -> Result<i64> {
    run_db(move || repos::links::count(handle)).await
}

#[frb]
pub async fn db_links_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::links::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_links_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::links::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_links_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::links::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_links_remove_by_type(handle: i64, type_data: String) -> Result<i64> {
    run_db(move || Ok(repos::links::remove_by_type(handle, &type_data)? as i64)).await
}

#[frb]
pub async fn db_links_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::links::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 追更
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_follows_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::follows::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_follows_get_by_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::follows::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_follows_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::follows::get_all(handle)?))).await
}

#[frb]
pub async fn db_follows_list_active(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::follows::list_active(handle)?))).await
}

#[frb]
pub async fn db_follows_count(handle: i64) -> Result<i64> {
    run_db(move || repos::follows::count(handle)).await
}

#[frb]
pub async fn db_follows_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::follows::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_follows_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::follows::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_follows_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::follows::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 搜索订阅
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_search_subscriptions_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::search_subscriptions::get_by_id(
            handle, id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_get_by_key(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::search_subscriptions::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_get_all(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::search_subscriptions::get_all(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_list_active(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(
            repos::search_subscriptions::list_active(handle)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_count(handle: i64) -> Result<i64> {
    run_db(move || repos::search_subscriptions::count(handle)).await
}

#[frb]
pub async fn db_search_subscriptions_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::search_subscriptions::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_put_many(
    handle: i64,
    records_json: String,
) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::search_subscriptions::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_search_subscriptions_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::search_subscriptions::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 阅读偏好与已读章节
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_read_preferences_get_by_key(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::reader::preference_get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_read_preferences_get_all(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::reader::preference_get_all(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_read_preferences_list_active(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::reader::preference_list_active(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_read_preferences_count(handle: i64) -> Result<i64> {
    run_db(move || repos::reader::preference_count(handle)).await
}

#[frb]
pub async fn db_read_preferences_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::reader::preference_put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_read_preferences_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::reader::preference_put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_read_preferences_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::reader::preference_remove_all(handle)? as i64)).await
}

#[frb]
pub async fn db_read_chapters_get_by_key(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::reader::chapter_get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_read_chapters_list_by_comic(
    handle: i64,
    source: String,
    comic_id: String,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::reader::chapter_list_by_comic(
            handle, &source, &comic_id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_read_chapters_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::reader::chapter_get_all(handle)?))).await
}

#[frb]
pub async fn db_read_chapters_count(handle: i64) -> Result<i64> {
    run_db(move || repos::reader::chapter_count(handle)).await
}

#[frb]
pub async fn db_read_chapters_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::reader::chapter_put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_read_chapters_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::reader::chapter_put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_read_chapters_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::reader::chapter_remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 章节人为已读标记（Rossi 扩展）
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_chapter_read_marks_get_by_key(
    handle: i64,
    unique_key: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::reader::chapter_mark_get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_chapter_read_marks_list_by_comic(
    handle: i64,
    source: String,
    comic_id: String,
) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(
            repos::reader::chapter_mark_list_by_comic(handle, &source, &comic_id)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_chapter_read_marks_get_all(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(
            repos::reader::chapter_mark_get_all(handle)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_chapter_read_marks_count(handle: i64) -> Result<i64> {
    run_db(move || repos::reader::chapter_mark_count(handle)).await
}

#[frb]
pub async fn db_chapter_read_marks_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::reader::chapter_mark_put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_chapter_read_marks_put_many(
    handle: i64,
    records_json: String,
) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::reader::chapter_mark_put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_chapter_read_marks_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::reader::chapter_mark_remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 搜索书签
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_bookmarks_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::bookmarks::get_by_id(handle, id)?))).await
}

#[frb]
pub async fn db_bookmarks_get_by_key(handle: i64, unique_key: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::bookmarks::get_by_key(
            handle,
            &unique_key,
        )?))
    })
    .await
}

#[frb]
pub async fn db_bookmarks_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::bookmarks::get_all(handle)?))).await
}

#[frb]
pub async fn db_bookmarks_count(handle: i64) -> Result<i64> {
    run_db(move || repos::bookmarks::count(handle)).await
}

#[frb]
pub async fn db_bookmarks_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::bookmarks::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_bookmarks_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::bookmarks::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_bookmarks_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::bookmarks::remove_all(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 下载任务
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_download_tasks_get_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::download_tasks::get_by_id(
            handle, id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_download_tasks_get_all(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::download_tasks::get_all(handle)?))).await
}

#[frb]
pub async fn db_download_tasks_list_incomplete(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::download_tasks::list_incomplete(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_download_tasks_list_completed(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::download_tasks::list_completed(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_download_tasks_list_by_comic_id(handle: i64, comic_id: String) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(
            repos::download_tasks::list_by_comic_id(handle, &comic_id)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_download_tasks_count(handle: i64) -> Result<i64> {
    run_db(move || repos::download_tasks::count(handle)).await
}

#[frb]
pub async fn db_download_tasks_count_incomplete(handle: i64) -> Result<i64> {
    run_db(move || repos::download_tasks::count_incomplete(handle)).await
}

#[frb]
pub async fn db_download_tasks_put(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::download_tasks::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_download_tasks_put_many(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::download_tasks::put_many(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_download_tasks_remove_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::download_tasks::remove_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_download_tasks_remove_by_ids(handle: i64, ids: Vec<i64>) -> Result<i64> {
    run_db(move || Ok(repos::download_tasks::remove_by_ids(handle, &ids)? as i64)).await
}

#[frb]
pub async fn db_download_tasks_remove_all(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::download_tasks::remove_all(handle)? as i64)).await
}

/// 单事务：写下载记录 + 下载书架根链接，返回记录主键。
#[frb]
pub async fn db_download_tasks_save_download_record_with_root_link(
    handle: i64,
    record_json: String,
    link_unique_key: String,
    link_comic_key: String,
    device_id: String,
) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::download_tasks::save_download_record_with_root_link(
            handle,
            &record,
            &link_unique_key,
            &link_comic_key,
            &device_id,
        )
    })
    .await
}

// ---------------------------------------------------------------------------
// 插件
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_plugins_list_infos(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::plugins::list_infos(handle)?))).await
}

#[frb]
pub async fn db_plugins_list_infos_with_scripts(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(
            repos::plugins::list_infos_with_scripts(handle)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_plugins_get_info_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::plugins::get_info_by_id(
            handle, id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_plugins_get_info_by_uuid(handle: i64, uuid: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::plugins::get_info_by_uuid(
            handle, &uuid,
        )?))
    })
    .await
}

#[frb]
pub async fn db_plugins_get_info_with_script_by_uuid(
    handle: i64,
    uuid: String,
) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(
            repos::plugins::get_info_with_script_by_uuid(handle, &uuid)?,
        ))
    })
    .await
}

#[frb]
pub async fn db_plugins_get_script_by_uuid(handle: i64, uuid: String) -> Result<String> {
    run_db(move || repos::plugins::get_script_by_uuid(handle, &uuid)).await
}

#[frb]
pub async fn db_plugins_get_script_revision_by_uuid(handle: i64, uuid: String) -> Result<String> {
    run_db(move || repos::plugins::get_script_revision_by_uuid(handle, &uuid)).await
}

#[frb]
pub async fn db_plugins_list_deleted_infos(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::plugins::list_deleted_infos(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_plugins_put_info(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::plugins::put_info(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_plugins_put_info_with_script(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::plugins::put_info_with_script(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_plugins_put_infos(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::plugins::put_infos(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_plugins_put_infos_with_scripts(
    handle: i64,
    records_json: String,
) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::plugins::put_infos_with_scripts(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_plugins_put_script(
    handle: i64,
    uuid: String,
    origin_script: String,
) -> Result<i64> {
    run_db(move || Ok(repos::plugins::put_script(handle, &uuid, &origin_script)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_script_by_uuid(handle: i64, uuid: String) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_script_by_uuid(handle, &uuid)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_info_by_id(handle: i64, id: i64) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_info_by_id(handle, id)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_infos_by_ids(handle: i64, ids: Vec<i64>) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_infos_by_ids(handle, &ids)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_all_infos(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_all_infos(handle)? as i64)).await
}

#[frb]
pub async fn db_plugins_list_configs(handle: i64) -> Result<String> {
    run_db(move || Ok(repos::records_json(repos::plugins::list_configs(handle)?))).await
}

#[frb]
pub async fn db_plugins_get_config_by_id(handle: i64, id: i64) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::plugins::get_config_by_id(
            handle, id,
        )?))
    })
    .await
}

#[frb]
pub async fn db_plugins_get_config_by_name(handle: i64, name: String) -> Result<Option<String>> {
    run_db(move || {
        Ok(repos::record_json(repos::plugins::get_config_by_name(
            handle, &name,
        )?))
    })
    .await
}

#[frb]
pub async fn db_plugins_put_config(handle: i64, record_json: String) -> Result<i64> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::plugins::put_config(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_plugins_put_configs(handle: i64, records_json: String) -> Result<Vec<i64>> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        repos::plugins::put_configs(handle, &records)
    })
    .await
}

#[frb]
pub async fn db_plugins_remove_config_by_ids(handle: i64, ids: Vec<i64>) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_config_by_ids(handle, &ids)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_config_by_name(handle: i64, name: String) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_config_by_name(handle, &name)? as i64)).await
}

#[frb]
pub async fn db_plugins_remove_all_configs(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::plugins::remove_all_configs(handle)? as i64)).await
}

// ---------------------------------------------------------------------------
// 用户设置
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_user_settings_get(handle: i64) -> Result<Option<String>> {
    run_db(move || Ok(repos::record_json(repos::user_settings::get(handle)?))).await
}

#[frb]
pub async fn db_user_settings_put(handle: i64, record_json: String) -> Result<()> {
    run_db(move || {
        let record = repos::parse_value(&record_json)?;
        repos::user_settings::put(handle, &record)
    })
    .await
}

#[frb]
pub async fn db_user_settings_get_global_data(handle: i64) -> Result<Option<String>> {
    run_db(move || repos::user_settings::get_global_setting_data(handle)).await
}

#[frb]
pub async fn db_user_settings_put_global_data(handle: i64, data: String) -> Result<()> {
    run_db(move || repos::user_settings::put_global_setting_data(handle, &data)).await
}

// ---------------------------------------------------------------------------
// 旧 Bika / 禁漫表
// ---------------------------------------------------------------------------

#[frb]
pub async fn db_legacy_list_bika_histories(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::legacy::list_bika_histories(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_legacy_list_bika_downloads(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::legacy::list_bika_downloads(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_legacy_list_jm_favorites(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::legacy::list_jm_favorites(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_legacy_list_jm_histories(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::legacy::list_jm_histories(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_legacy_list_jm_downloads(handle: i64) -> Result<String> {
    run_db(move || {
        Ok(repos::records_json(repos::legacy::list_jm_downloads(
            handle,
        )?))
    })
    .await
}

#[frb]
pub async fn db_legacy_clear_bika_histories(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::legacy::clear_bika_histories(handle)? as i64)).await
}

#[frb]
pub async fn db_legacy_clear_bika_downloads(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::legacy::clear_bika_downloads(handle)? as i64)).await
}

#[frb]
pub async fn db_legacy_clear_jm_favorites(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::legacy::clear_jm_favorites(handle)? as i64)).await
}

#[frb]
pub async fn db_legacy_clear_jm_histories(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::legacy::clear_jm_histories(handle)? as i64)).await
}

#[frb]
pub async fn db_legacy_clear_jm_downloads(handle: i64) -> Result<i64> {
    run_db(move || Ok(repos::legacy::clear_jm_downloads(handle)? as i64)).await
}

#[frb]
pub async fn db_legacy_restore_bika_histories(handle: i64, records_json: String) -> Result<i64> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        Ok(repos::legacy::restore_bika_histories(handle, &records)? as i64)
    })
    .await
}

#[frb]
pub async fn db_legacy_restore_bika_downloads(handle: i64, records_json: String) -> Result<i64> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        Ok(repos::legacy::restore_bika_downloads(handle, &records)? as i64)
    })
    .await
}

#[frb]
pub async fn db_legacy_restore_jm_favorites(handle: i64, records_json: String) -> Result<i64> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        Ok(repos::legacy::restore_jm_favorites(handle, &records)? as i64)
    })
    .await
}

#[frb]
pub async fn db_legacy_restore_jm_histories(handle: i64, records_json: String) -> Result<i64> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        Ok(repos::legacy::restore_jm_histories(handle, &records)? as i64)
    })
    .await
}

#[frb]
pub async fn db_legacy_restore_jm_downloads(handle: i64, records_json: String) -> Result<i64> {
    run_db(move || {
        let records = repos::parse_records(&records_json)?;
        Ok(repos::legacy::restore_jm_downloads(handle, &records)? as i64)
    })
    .await
}

// ---------------------------------------------------------------------------
// 云同步与备份
// ---------------------------------------------------------------------------

/// 原子替换云同步覆盖的全部漫画域数据。
#[frb]
pub async fn db_replace_synced_comic_data(handle: i64, payload_json: String) -> Result<()> {
    run_db(move || {
        let payload = repos::parse_value(&payload_json)?;
        repos::sync_backup::replace_synced_comic_data(handle, &payload)
    })
    .await
}

/// 全库 JSON（键名与旧 ObjectBox 备份一致）。
#[frb]
pub async fn db_collect_all_data_json(
    handle: i64,
    remove_ids: bool,
    include_download_folders: bool,
    user_setting_json: Option<String>,
) -> Result<String> {
    run_db(move || {
        repos::sync_backup::collect_all_data_json(
            handle,
            remove_ids,
            include_download_folders,
            user_setting_json.as_deref(),
        )
    })
    .await
}

/// 原子导入备份数据，返回备份里的 `globalSettingData`（无则 null）。
#[frb]
pub async fn db_restore_backup_data(
    handle: i64,
    data_json: Option<String>,
    include_downloads: bool,
    device_id: String,
) -> Result<Option<String>> {
    run_db(move || {
        repos::sync_backup::restore_backup_data(
            handle,
            data_json.as_deref(),
            include_downloads,
            &device_id,
        )
    })
    .await
}

#[cfg(test)]
mod tests {
    use std::time::{SystemTime, UNIX_EPOCH};

    use super::*;

    #[tokio::test(flavor = "current_thread")]
    async fn run_db_leaves_the_async_worker_free() {
        let caller = std::thread::current().id();
        let worker = run_db(|| Ok::<_, anyhow::Error>(std::thread::current().id()))
            .await
            .unwrap();
        assert_ne!(caller, worker, "SQLite 调用必须在 blocking 线程池执行");
    }

    #[tokio::test(flavor = "current_thread")]
    async fn database_api_crud_and_transaction() {
        let dir = std::env::temp_dir().join("breeze_database_api_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let unique = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let path = dir.join(format!("api_{}_{unique}.sqlite3", std::process::id()));

        let handle = db_open(path.to_string_lossy().into_owned()).await.unwrap();
        db_execute_script(
            handle,
            "CREATE TABLE t(id INTEGER PRIMARY KEY, v TEXT)".into(),
        )
        .await
        .unwrap();
        let inserted = db_execute(
            handle,
            "INSERT INTO t(v) VALUES(?1)".into(),
            r#"["a"]"#.into(),
        )
        .await
        .unwrap();
        assert!(inserted.contains(r#""lastInsertId":1"#), "{inserted}");
        assert_eq!(
            db_query(handle, "SELECT COUNT(*) AS c FROM t".into(), "[]".into())
                .await
                .unwrap(),
            r#"[{"c":1}]"#
        );

        let tx = db_begin(handle, true).await.unwrap();
        db_execute(tx, "INSERT INTO t(v) VALUES(?1)".into(), r#"["b"]"#.into())
            .await
            .unwrap();
        db_commit(tx).await.unwrap();
        assert_eq!(
            db_query(handle, "SELECT COUNT(*) AS c FROM t".into(), "[]".into())
                .await
                .unwrap(),
            r#"[{"c":2}]"#
        );

        let read_tx = db_begin(handle, false).await.unwrap();
        assert_eq!(
            db_query(read_tx, "SELECT COUNT(*) AS c FROM t".into(), "[]".into())
                .await
                .unwrap(),
            r#"[{"c":2}]"#
        );
        db_rollback(read_tx).await.unwrap();

        db_close(handle).await.unwrap();
        let _ = std::fs::remove_file(path);
    }
}
