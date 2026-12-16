//! 已下载漫画的持久化（`UnifiedComicDownload`）。
//!
//! 字段与 Dart 侧 `UnifiedComicDownload` 对齐；`chapters` 存 JSON 数组，
//! 每个章节带自己的分页元数据（插件返回的 url / path + canonical 资产相对路径）。

use anyhow::{Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use crate::db::Db;
use crate::db::plugins::now_millis;

pub const TABLE: &str = "UnifiedComicDownload";

/// 章节里的一页。
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PageRecord {
    /// 页序号，从 0 开始。
    #[serde(default)]
    pub index: u32,
    /// 插件返回的原始图片地址。
    #[serde(default)]
    pub url: String,
    /// 插件返回的原始 path（部分插件用它做文件名来源）。
    #[serde(default)]
    pub path: String,
    /// 相对 `<data-dir>/downloads` 的 canonical 资产路径。
    #[serde(default)]
    pub asset: String,
    /// 计算资产文件名用的 key。
    ///
    /// 与 App 保持一致：优先插件返回的 `path`（`DownloadAssetStore` 也用它），
    /// 缺失时退回 `url`。同一章内出现重复 key 时 worker 会加 `<index>-` 前缀，
    /// 保证不会互相覆盖；这里存的就是最终用于 hash 的字符串。
    #[serde(default)]
    pub asset_key: String,
}

impl PageRecord {
    /// 实际用于计算资产文件名的 key（兼容 App 写入的旧行）。
    pub fn resolved_asset_key(&self) -> &str {
        if !self.asset_key.trim().is_empty() {
            &self.asset_key
        } else if !self.path.trim().is_empty() {
            &self.path
        } else {
            &self.url
        }
    }
}

/// 一个已下载章节。
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ChapterRecord {
    /// 章节身份（插件 logical key）。
    #[serde(default, alias = "id", alias = "logicalKey")]
    pub key: String,
    #[serde(default, alias = "name")]
    pub title: String,
    #[serde(default)]
    pub order: i64,
    #[serde(default)]
    pub pages: Vec<PageRecord>,
}

impl ChapterRecord {
    pub fn page_count(&self) -> usize {
        self.pages.len()
    }
}

/// 一本已下载漫画。
#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ComicRecord {
    pub source: String,
    pub comic_id: String,
    pub title: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub cover: Value,
    #[serde(default)]
    pub creator: Value,
    #[serde(default)]
    pub title_meta: Value,
    #[serde(default)]
    pub metadata: Value,
    #[serde(default)]
    pub total_views: i64,
    #[serde(default)]
    pub total_likes: i64,
    #[serde(default)]
    pub total_comments: i64,
    #[serde(default)]
    pub is_favourite: bool,
    #[serde(default)]
    pub is_liked: bool,
    #[serde(default)]
    pub allow_comment: bool,
    #[serde(default)]
    pub allow_like: bool,
    #[serde(default)]
    pub allow_favorite: bool,
    #[serde(default)]
    pub allow_download: bool,
    #[serde(default)]
    pub chapters: Vec<ChapterRecord>,
    #[serde(default)]
    pub detail: Value,
    #[serde(default)]
    pub storage_root: String,
    #[serde(default)]
    pub created_at: i64,
    #[serde(default)]
    pub updated_at: i64,
    #[serde(default)]
    pub downloaded_at: i64,
}

impl ComicRecord {
    pub fn new(source: &str, comic_id: &str, title: &str) -> Self {
        let now = now_millis();
        Self {
            source: source.trim().to_string(),
            comic_id: comic_id.trim().to_string(),
            title: title.trim().to_string(),
            description: String::new(),
            cover: Value::Null,
            creator: Value::Null,
            title_meta: json!([]),
            metadata: json!([]),
            total_views: 0,
            total_likes: 0,
            total_comments: 0,
            is_favourite: false,
            is_liked: false,
            allow_comment: false,
            allow_like: false,
            allow_favorite: false,
            allow_download: true,
            chapters: Vec::new(),
            detail: Value::Null,
            storage_root: String::new(),
            created_at: now,
            updated_at: now,
            downloaded_at: now,
        }
    }

    pub fn unique_key(&self) -> String {
        unique_key(&self.source, &self.comic_id)
    }

    pub fn total_pages(&self) -> usize {
        self.chapters.iter().map(ChapterRecord::page_count).sum()
    }
}

/// `uniqueKey` 与 Dart 侧 `buildDownloadTaskKey` 一致：`"{source}:{comicId}"`。
pub fn unique_key(source: &str, comic_id: &str) -> String {
    format!("{}:{}", source.trim(), comic_id.trim())
}

/// 列表（不带 `chapters` / `detailJson` 大字段）。
///
/// 返回的行保留字段名（camelCase），并补一个 `chapterCount` / `pageCount`
/// 便于书架直接显示，不必再拉详情。
pub fn list_light(db: &Db, limit: usize, offset: usize) -> Result<Vec<Value>> {
    let rows = db.rows(
        &format!(
            "SELECT \"id\",\"uniqueKey\",\"source\",\"comicId\",\"title\",\"description\",\
             \"storageRoot\",\"createdAt\",\"updatedAt\",\"downloadedAt\",\"totalViews\",\
             \"totalLikes\",\"totalComments\",\"isFavourite\",\"isLiked\",\"allowComment\",\
             \"allowLike\",\"allowFavorite\",\"allowDownload\",\"cover\",\"creator\",\
             \"titleMeta\",\"metadata\",\"chapters\" \
             FROM \"{TABLE}\" WHERE \"deleted\" = 0 \
             ORDER BY \"downloadedAt\" DESC, \"id\" DESC LIMIT ? OFFSET ?"
        ),
        &[json!(limit as i64), json!(offset as i64)],
    )?;
    Ok(rows
        .into_iter()
        .map(|mut row| {
            let chapters = decode_chapters(row.get("chapters"));
            let chapter_count = chapters.len();
            let page_count: usize = chapters.iter().map(ChapterRecord::page_count).sum();
            if let Some(map) = row.as_object_mut() {
                map.remove("chapters");
                map.insert("chapterCount".to_string(), json!(chapter_count));
                map.insert("pageCount".to_string(), json!(page_count));
            }
            row
        })
        .collect())
}

/// 按 source + comicId 读一本（含章节与详情）。
pub fn get(db: &Db, source: &str, comic_id: &str) -> Result<Option<ComicRecord>> {
    let Some(row) = db.row(
        &format!("SELECT * FROM \"{TABLE}\" WHERE \"uniqueKey\" = ? AND \"deleted\" = 0"),
        &[Value::String(unique_key(source, comic_id))],
    )?
    else {
        return Ok(None);
    };
    Ok(Some(record_from_row(row)?))
}

/// 单章（含分页与资产路径）。
pub fn get_chapter(
    db: &Db,
    source: &str,
    comic_id: &str,
    chapter_key: &str,
) -> Result<Option<(ComicRecord, ChapterRecord)>> {
    let Some(record) = get(db, source, comic_id)? else {
        return Ok(None);
    };
    let Some(chapter) = record
        .chapters
        .iter()
        .find(|chapter| chapter.key == chapter_key)
        .cloned()
    else {
        return Ok(None);
    };
    Ok(Some((record, chapter)))
}

/// 写入（或覆盖）一本下载记录。
pub fn upsert(db: &Db, record: &ComicRecord) -> Result<()> {
    let chapters = serde_json::to_string(&record.chapters).context("encode chapters JSON")?;
    db.execute(
        &format!(
            "INSERT INTO \"{TABLE}\" \
             (\"uniqueKey\",\"source\",\"comicId\",\"title\",\"description\",\"storageRoot\",\
              \"createdAt\",\"updatedAt\",\"downloadedAt\",\"deleted\",\"schemaVersion\",\
              \"totalViews\",\"totalLikes\",\"totalComments\",\"isFavourite\",\"isLiked\",\
              \"allowComment\",\"allowLike\",\"allowFavorite\",\"allowDownload\",\"cover\",\
              \"creator\",\"titleMeta\",\"metadata\",\"chapters\",\"detailJson\") \
             VALUES (?,?,?,?,?,?,?,?,?,0,1,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?) \
             ON CONFLICT(\"uniqueKey\") DO UPDATE SET \
              \"title\"=excluded.\"title\",\"description\"=excluded.\"description\",\
              \"storageRoot\"=excluded.\"storageRoot\",\"updatedAt\"=excluded.\"updatedAt\",\
              \"downloadedAt\"=excluded.\"downloadedAt\",\"totalViews\"=excluded.\"totalViews\",\
              \"totalLikes\"=excluded.\"totalLikes\",\"totalComments\"=excluded.\"totalComments\",\
              \"isFavourite\"=excluded.\"isFavourite\",\"isLiked\"=excluded.\"isLiked\",\
              \"allowComment\"=excluded.\"allowComment\",\"allowLike\"=excluded.\"allowLike\",\
              \"allowFavorite\"=excluded.\"allowFavorite\",\
              \"allowDownload\"=excluded.\"allowDownload\",\"cover\"=excluded.\"cover\",\
              \"creator\"=excluded.\"creator\",\"titleMeta\"=excluded.\"titleMeta\",\
              \"metadata\"=excluded.\"metadata\",\"chapters\"=excluded.\"chapters\",\
              \"detailJson\"=excluded.\"detailJson\",\"deleted\"=0"
        ),
        &[
            Value::String(record.unique_key()),
            Value::String(record.source.clone()),
            Value::String(record.comic_id.clone()),
            Value::String(record.title.clone()),
            Value::String(record.description.clone()),
            Value::String(record.storage_root.clone()),
            json!(record.created_at),
            json!(now_millis()),
            json!(record.downloaded_at),
            json!(record.total_views),
            json!(record.total_likes),
            json!(record.total_comments),
            json!(i64::from(record.is_favourite)),
            json!(i64::from(record.is_liked)),
            json!(i64::from(record.allow_comment)),
            json!(i64::from(record.allow_like)),
            json!(i64::from(record.allow_favorite)),
            json!(i64::from(record.allow_download)),
            Value::String(record.cover.to_string()),
            Value::String(record.creator.to_string()),
            Value::String(record.title_meta.to_string()),
            Value::String(record.metadata.to_string()),
            Value::String(chapters),
            Value::String(record.detail.to_string()),
        ],
    )
    .context("upsert UnifiedComicDownload")?;
    Ok(())
}

/// 只更新章节列表（删章节时用）。
pub fn update_chapters(
    db: &Db,
    source: &str,
    comic_id: &str,
    chapters: &[ChapterRecord],
) -> Result<()> {
    db.execute(
        &format!(
            "UPDATE \"{TABLE}\" SET \"chapters\" = ?, \"updatedAt\" = ? WHERE \"uniqueKey\" = ?"
        ),
        &[
            Value::String(serde_json::to_string(chapters).context("encode chapters JSON")?),
            json!(now_millis()),
            Value::String(unique_key(source, comic_id)),
        ],
    )?;
    Ok(())
}

/// 软删除一本（墓碑）。
pub fn soft_delete(db: &Db, source: &str, comic_id: &str) -> Result<bool> {
    let changes = db.execute(
        &format!(
            "UPDATE \"{TABLE}\" SET \"deleted\" = 1, \"updatedAt\" = ? \
             WHERE \"uniqueKey\" = ? AND \"deleted\" = 0"
        ),
        &[
            json!(now_millis()),
            Value::String(unique_key(source, comic_id)),
        ],
    )?;
    Ok(changes > 0)
}

fn record_from_row(row: Value) -> Result<ComicRecord> {
    let text = |key: &str| -> String {
        row.get(key)
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_string()
    };
    let number = |key: &str| -> i64 { row.get(key).and_then(Value::as_i64).unwrap_or_default() };
    let flag = |key: &str| -> bool { number(key) != 0 };
    let json_value = |key: &str| -> Value {
        row.get(key)
            .and_then(Value::as_str)
            .and_then(|raw| serde_json::from_str::<Value>(raw).ok())
            .unwrap_or(Value::Null)
    };

    Ok(ComicRecord {
        source: text("source"),
        comic_id: text("comicId"),
        title: text("title"),
        description: text("description"),
        cover: json_value("cover"),
        creator: json_value("creator"),
        title_meta: json_value("titleMeta"),
        metadata: json_value("metadata"),
        total_views: number("totalViews"),
        total_likes: number("totalLikes"),
        total_comments: number("totalComments"),
        is_favourite: flag("isFavourite"),
        is_liked: flag("isLiked"),
        allow_comment: flag("allowComment"),
        allow_like: flag("allowLike"),
        allow_favorite: flag("allowFavorite"),
        allow_download: flag("allowDownload"),
        chapters: decode_chapters(row.get("chapters")),
        detail: json_value("detailJson"),
        storage_root: text("storageRoot"),
        created_at: number("createdAt"),
        updated_at: number("updatedAt"),
        downloaded_at: number("downloadedAt"),
    })
}

fn decode_chapters(raw: Option<&Value>) -> Vec<ChapterRecord> {
    raw.and_then(Value::as_str)
        .filter(|text| !text.trim().is_empty())
        .and_then(|text| serde_json::from_str::<Vec<ChapterRecord>>(text).ok())
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::temp_db;

    fn sample() -> ComicRecord {
        let mut record = ComicRecord::new("bika", "comic-1", "Comic One");
        record.chapters.push(ChapterRecord {
            key: "ch-1".to_string(),
            title: "Chapter 1".to_string(),
            order: 1,
            pages: vec![PageRecord {
                index: 0,
                url: "https://example.com/1.webp".to_string(),
                path: "1.webp".to_string(),
                asset: "f_1/f_2/f_3/f_4".to_string(),
                asset_key: "1.webp".to_string(),
            }],
        });
        record
    }

    #[test]
    fn upsert_and_read_back() {
        let (db, path) = temp_db("downloads_upsert");
        let record = sample();
        upsert(&db, &record).unwrap();

        let loaded = get(&db, "bika", "comic-1").unwrap().unwrap();
        assert_eq!(loaded.title, "Comic One");
        assert_eq!(loaded.chapters.len(), 1);
        assert_eq!(loaded.chapters[0].pages[0].asset, "f_1/f_2/f_3/f_4");
        assert_eq!(loaded.total_pages(), 1);

        let (_, chapter) = get_chapter(&db, "bika", "comic-1", "ch-1")
            .unwrap()
            .unwrap();
        assert_eq!(chapter.title, "Chapter 1");

        let light = list_light(&db, 10, 0).unwrap();
        assert_eq!(light.len(), 1);
        assert_eq!(light[0]["chapterCount"], json!(1));
        assert_eq!(light[0]["pageCount"], json!(1));
        assert!(light[0].get("chapters").is_none());

        assert!(soft_delete(&db, "bika", "comic-1").unwrap());
        assert!(get(&db, "bika", "comic-1").unwrap().is_none());
        assert!(list_light(&db, 10, 0).unwrap().is_empty());
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }
}
