//! 下载队列端到端：mock 图源 + 测试插件 → 落盘 → 资产服务 → 流式导出 → 删除清理。

mod common;

use std::io::Read;
use std::path::PathBuf;

use axum::http::{Method, StatusCode};
use breeze_server::app;
use serde_json::json;

fn png_body_len(path_segment: &str) -> usize {
    common::TEST_PNG.len() + path_segment.len()
}

async fn files_under(root: &PathBuf) -> Vec<PathBuf> {
    let mut found = Vec::new();
    let mut stack = vec![root.clone()];
    while let Some(dir) = stack.pop() {
        let Ok(entries) = std::fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                stack.push(path);
            } else {
                found.push(path);
            }
        }
    }
    found
}

#[tokio::test]
async fn download_task_end_to_end_asset_and_export() {
    let state = common::state();
    let downloads_root = state.config.downloads_root();
    let (base, server) = common::spawn_image_server().await;
    let uuid = "it-download-uuid";
    common::install_test_plugin(&state, uuid, &base).await;
    let router = app(state.clone());

    // 1) 入队
    let created = common::post(
        &router,
        "/api/v1/downloads/tasks",
        json!({ "source": uuid, "comicId": "comic-1" }),
    )
    .await;
    assert_eq!(created.status, StatusCode::ACCEPTED, "{}", created.text());
    let key = created.json()["task"]["key"]
        .as_str()
        .expect("task key")
        .to_string();
    assert_eq!(key, format!("{uuid}:comic-1"));

    // 2) 等 worker 跑完
    let task = common::wait_for_task(&router, &key).await;
    assert_eq!(task["status"], json!("completed"), "task: {task}");
    assert_eq!(task["totalChapters"], json!(2));
    assert_eq!(task["doneChapters"], json!(2));
    assert_eq!(task["pagesDone"], json!(4));

    // 3) 磁盘上按 canonical 布局写了 4 张图
    let files = files_under(&downloads_root).await;
    assert_eq!(files.len(), 4, "unexpected files: {files:?}");
    for file in &files {
        assert!(file.starts_with(&downloads_root));
        let relative = file.strip_prefix(&downloads_root).unwrap();
        // f_<hash>/f_<hash>/f_<hash>/f_<hash>
        assert_eq!(relative.components().count(), 4, "{relative:?}");
        for component in relative.components() {
            assert!(
                component.as_os_str().to_string_lossy().starts_with("f_"),
                "non-hashed segment in {relative:?}"
            );
        }
    }

    // 4) 漫画列表与详情
    let list = common::get(&router, "/api/v1/downloads/comics").await;
    assert_eq!(list.status, StatusCode::OK);
    let items = list.json()["items"].as_array().cloned().unwrap();
    assert_eq!(items.len(), 1);
    assert_eq!(items[0]["title"], json!("Test Comic"));
    assert_eq!(items[0]["chapterCount"], json!(2));
    assert_eq!(items[0]["pageCount"], json!(4));
    assert!(items[0].get("chapters").is_none());

    let detail = common::get(&router, &format!("/api/v1/downloads/comics/{uuid}/comic-1")).await;
    assert_eq!(detail.status, StatusCode::OK);
    let comic = detail.json()["comic"].clone();
    assert_eq!(comic["title"], json!("Test Comic"));
    assert_eq!(comic["description"], json!("integration test comic"));
    assert_eq!(comic["totalViews"], json!(7));
    assert_eq!(comic["isFavourite"], json!(true));
    assert_eq!(comic["chapters"].as_array().unwrap().len(), 2);

    // 5) 章节详情带资产 URL
    let chapter = common::get(
        &router,
        &format!("/api/v1/downloads/comics/{uuid}/comic-1/chapters/ch1"),
    )
    .await;
    assert_eq!(chapter.status, StatusCode::OK, "{}", chapter.text());
    let chapter_body = chapter.json();
    let pages = chapter_body["chapter"]["pages"]
        .as_array()
        .cloned()
        .unwrap();
    assert_eq!(pages.len(), 2);
    let asset_url = pages[0]["assetUrl"].as_str().unwrap().to_string();
    assert!(asset_url.starts_with("/api/v1/downloads/assets?"));

    // 6) 资产服务：字节、Content-Type、缓存头、ETag、304
    let asset = common::get(&router, &asset_url).await;
    assert_eq!(asset.status, StatusCode::OK, "{}", asset.text());
    assert_eq!(asset.headers["content-type"], "image/png");
    let cache_control = asset.headers["cache-control"].to_str().unwrap();
    assert!(cache_control.contains("immutable"), "{cache_control}");
    assert!(cache_control.contains("max-age=31536000"));
    assert!(asset.body.starts_with(&[0x89, 0x50, 0x4E, 0x47]));
    assert_eq!(asset.body.len(), png_body_len("ch1-1.png"));

    let etag = asset.headers["etag"].to_str().unwrap().to_string();
    let encoded_etag = etag.replace('"', "%22");
    let revalidated = common::get(&router, &format!("{asset_url}&etag={encoded_etag}")).await;
    assert_eq!(revalidated.status, StatusCode::NOT_MODIFIED);
    assert!(revalidated.body.is_empty());
    // 304 少 CORS 头的话，浏览器会把整次重验证当成跨域失败。
    assert_eq!(revalidated.headers["access-control-allow-origin"], "*");

    // 7) 路径穿越：hashed 布局下找不到文件，且不会越出根目录
    for evil in [
        "../../../etc/passwd",
        "/etc/passwd",
        "..\\..\\windows\\win.ini",
        "f_1/../../root.png",
    ] {
        let encoded = evil.replace('/', "%2F");
        let response = common::get(
            &router,
            &format!("/api/v1/downloads/assets?source={uuid}&comicId=comic-1&chapterId=ch1&path={encoded}"),
        )
        .await;
        assert_eq!(response.status, StatusCode::NOT_FOUND, "evil path {evil}");
        let files = files_under(&downloads_root).await;
        assert_eq!(files.len(), 4, "evil path {evil} created a file");
        for file in files {
            assert!(file.starts_with(&downloads_root));
        }
    }

    // 8) 流式导出并用 zip::ZipArchive 校验
    for format in ["zip", "cbz"] {
        let export = common::call_raw(
            &router,
            Method::GET,
            &format!("/api/v1/downloads/comics/{uuid}/comic-1/export?format={format}"),
            &[("origin", "http://localhost:3000")],
            None,
        )
        .await;
        assert_eq!(export.status, StatusCode::OK, "{}", export.text());
        assert_eq!(export.headers["content-type"], "application/zip");
        let disposition = export.headers["content-disposition"].to_str().unwrap();
        assert!(disposition.contains(&format!(".{format}")), "{disposition}");

        // 浏览器下载：跨源响应要带 CORS 头，且文件名（含 UTF-8 形式）必须可读。
        assert_eq!(export.headers["access-control-allow-origin"], "*");
        let exposed = export.headers["access-control-expose-headers"]
            .to_str()
            .unwrap()
            .to_ascii_lowercase();
        assert!(exposed.contains("content-disposition"), "{exposed}");
        assert!(disposition.contains("filename*=UTF-8''"), "{disposition}");

        let mut archive = zip::ZipArchive::new(std::io::Cursor::new(export.body.clone()))
            .expect("exported bytes are a valid ZIP");
        let names: Vec<String> = (0..archive.len())
            .map(|index| archive.by_index(index).unwrap().name().to_string())
            .collect();
        assert!(names.contains(&"metadata.json".to_string()), "{names:?}");
        assert!(names.contains(&"chapters.json".to_string()));
        assert!(
            names.contains(&"001 - Chapter One/001.png".to_string()),
            "{names:?}"
        );
        assert!(names.contains(&"002 - Chapter Two/002.png".to_string()));

        let mut entry = archive
            .by_name("001 - Chapter One/001.png")
            .expect("page entry");
        assert_eq!(entry.compression(), zip::CompressionMethod::Stored);
        let mut bytes = Vec::new();
        entry.read_to_end(&mut bytes).unwrap();
        assert_eq!(bytes.len(), png_body_len("ch1-1.png"));
        assert!(bytes.starts_with(common::TEST_PNG));
    }

    // 9) 导出指定章节
    let partial = common::get(
        &router,
        &format!("/api/v1/downloads/comics/{uuid}/comic-1/export?format=zip&chapters=ch2"),
    )
    .await;
    assert_eq!(partial.status, StatusCode::OK);
    let mut archive = zip::ZipArchive::new(std::io::Cursor::new(partial.body)).unwrap();
    let names: Vec<String> = (0..archive.len())
        .map(|index| archive.by_index(index).unwrap().name().to_string())
        .collect();
    assert!(names.iter().any(|name| name.contains("Chapter Two")));
    assert!(!names.iter().any(|name| name.contains("Chapter One")));

    // 10) 删除章节 → 文件消失、资产 404、导出的漫画记录少一章
    let deleted = common::delete(
        &router,
        &format!("/api/v1/downloads/comics/{uuid}/comic-1/chapters/ch1"),
    )
    .await;
    assert_eq!(deleted.status, StatusCode::OK, "{}", deleted.text());
    assert_eq!(deleted.json()["filesRemoved"], json!(true));
    assert_eq!(
        common::get(&router, &asset_url).await.status,
        StatusCode::NOT_FOUND
    );
    let detail = common::get(&router, &format!("/api/v1/downloads/comics/{uuid}/comic-1")).await;
    assert_eq!(detail.json()["comic"]["chapterCount"], json!(1));

    // 11) 删除整本 → 记录 404、目录清空
    let deleted =
        common::delete(&router, &format!("/api/v1/downloads/comics/{uuid}/comic-1")).await;
    assert_eq!(deleted.status, StatusCode::OK, "{}", deleted.text());
    assert_eq!(
        common::get(&router, &format!("/api/v1/downloads/comics/{uuid}/comic-1"))
            .await
            .status,
        StatusCode::NOT_FOUND
    );
    assert!(files_under(&downloads_root).await.is_empty());

    server.abort();
}

#[tokio::test]
async fn download_task_lifecycle_delete_and_retry() {
    let state = common::state();
    let (base, server) = common::spawn_image_server().await;
    let uuid = "it-task-lifecycle-uuid";
    common::install_test_plugin(&state, uuid, &base).await;
    let router = app(state.clone());

    let created = common::post(
        &router,
        "/api/v1/downloads/tasks",
        json!({ "source": uuid, "comicId": "comic-2", "chapters": ["ch2"] }),
    )
    .await;
    assert_eq!(created.status, StatusCode::ACCEPTED);
    let key = created.json()["task"]["key"].as_str().unwrap().to_string();

    // 同一本重复入队不会起第二个任务
    let again = common::post(
        &router,
        "/api/v1/downloads/tasks",
        json!({ "source": uuid, "comicId": "comic-2" }),
    )
    .await;
    assert_eq!(again.json()["task"]["key"], json!(key));

    let task = common::wait_for_task(&router, &key).await;
    assert_eq!(task["status"], json!("completed"), "{task}");
    assert_eq!(task["totalChapters"], json!(1), "only ch2 requested");
    assert_eq!(task["pagesDone"], json!(2));

    // 章节过滤生效
    let detail = common::get(&router, &format!("/api/v1/downloads/comics/{uuid}/comic-2")).await;
    let chapters = detail.json()["comic"]["chapters"]
        .as_array()
        .cloned()
        .unwrap();
    assert_eq!(chapters.len(), 1);
    assert_eq!(chapters[0]["key"], json!("ch2"));

    // 重跑
    let retried = common::post(
        &router,
        &format!("/api/v1/downloads/tasks/{key}/retry"),
        json!({}),
    )
    .await;
    assert_eq!(retried.status, StatusCode::OK, "{}", retried.text());
    assert_eq!(retried.json()["task"]["status"], json!("queued"));
    let task = common::wait_for_task(&router, &key).await;
    assert_eq!(task["status"], json!("completed"));

    // 取消已结束的任务不报错（幂等）
    let cancelled = common::post(
        &router,
        &format!("/api/v1/downloads/tasks/{key}/cancel"),
        json!({}),
    )
    .await;
    assert_eq!(cancelled.status, StatusCode::OK);

    // 删除任务
    let removed = common::delete(&router, &format!("/api/v1/downloads/tasks/{key}")).await;
    assert_eq!(removed.status, StatusCode::OK);
    assert_eq!(removed.json()["deleted"], json!(true));
    assert_eq!(
        common::delete(&router, &format!("/api/v1/downloads/tasks/{key}"))
            .await
            .status,
        StatusCode::NOT_FOUND
    );

    // 未知插件入队被拒
    let rejected = common::post(
        &router,
        "/api/v1/downloads/tasks",
        json!({ "source": "no-such-plugin", "comicId": "x" }),
    )
    .await;
    assert_eq!(rejected.status, StatusCode::BAD_REQUEST);

    server.abort();
}
